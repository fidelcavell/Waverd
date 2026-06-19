import AppKit
import Foundation

/// Polls Keynote via AppleScript to detect slide changes and presentation mode status.
@MainActor
final class KeynoteSlideMonitor {
    
    // MARK: - Public state
    
    /// The slide number currently shown in Keynote. `nil` if Keynote is not running or no document is open.
    private(set) var currentSlide: Int? = nil
    
    /// `true` while Keynote is running with an open document.
    private(set) var isKeynoteActive: Bool = false
    
    /// `true` if Keynote is currently in presentation (play) mode.
    private(set) var isPlaying: Bool = false
    
    /// File path of the front Keynote document, updated on every poll.
    private(set) var currentDocumentPath: String? = nil
    
    /// Called on the main actor whenever the slide number changes.
    var onSlideChange: ((Int) -> Void)?
    
    /// Called once the first slide is detected after starting.
    var onFirstSlideDetected: ((Int) -> Void)?
    
    /// Called when Keynote enters or exits presentation mode.
    var onPlayingStateChange: ((Bool) -> Void)?
    
    /// Called when Apple Events permission is denied (error -1743).
    var onPermissionDenied: (() -> Void)?
    
    var onError: ((String) -> Void)?
    /// Called when opening a presentation times out.
    var onOpenTimeout: (() -> Void)?
    
    // MARK: - Private
    
    private var timer: Timer?
    private let pollInterval: TimeInterval = 0.5
    
    // Pre-compiled AppleScript — reused on every poll to avoid recompile overhead.
    private lazy var slideScript: NSAppleScript? = {
        let source = """
        if application id "com.apple.Keynote" is running then
            tell application id "com.apple.Keynote"
                set isPlaying to playing
                set currentSlideNum to 0
                set docPath to ""
                if (count of documents) > 0 then
                    try
                        tell front document
                            try
                                set currentSlideNum to slide number of current slide
                            end try
                            try
                                set docPath to POSIX path of (file as alias)
                            end try
                        end tell
                    end try
                end if
                return (isPlaying as text) & "," & (currentSlideNum as text) & "|||" & docPath
            end tell
        end if
        return "false,0|||"
        """
        let script = NSAppleScript(source: source)
        var err: NSDictionary?
        script?.compileAndReturnError(&err)
        return err == nil ? script : nil
    }()
    
    // MARK: - Lifecycle
    
    func start() {
        stop()
        // Fire immediately, then on every interval
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.poll()
        }
    }
    
    func stop() {
        timer?.invalidate()
        timer = nil
    }
    
    func reset() {
        stop()
        currentSlide = nil
        isKeynoteActive = false
        isPlaying = false
        currentDocumentPath = nil
    }
    
    /// Restores a previously-known document path after a `reset()`.
    /// Called by `RecordingViewModel.pauseRecording()` so the path-validation
    /// guard in `resumeRecording` / `resumeSlideLevelRecording` can still
    /// match against the correct file on the next attempt.
    func restoreDocumentPath(_ path: String) {
        currentDocumentPath = path
    }

    /// Brings Keynote to the front.
    func focusKeynote() {
        let source = """
        if application id "com.apple.Keynote" is running then
            tell application id "com.apple.Keynote"
                activate
            end tell
        end if
        """
        if let script = NSAppleScript(source: source) {
            var err: NSDictionary?
            script.executeAndReturnError(&err)
            checkPermissionError(err)
        }
    }

    /// Forcefully stops any currently playing presentation.
    func stopPresentation() {
        let source = """
        if application id "com.apple.Keynote" is running then
            tell application id "com.apple.Keynote"
                if playing is true then
                    stop
                end if
            end tell
        end if
        """
        if let script = NSAppleScript(source: source) {
            var err: NSDictionary?
            script.executeAndReturnError(&err)
            checkPermissionError(err)
        }
    }

    /// Returns the name (e.g. "MyPresentation.key") of the front Keynote document, or nil.
    func getCurrentDocumentPath() -> String? {
        let source = """
        if application id "com.apple.Keynote" is running then
            tell application id "com.apple.Keynote"
                if (count of documents) > 0 then
                    try
                        return POSIX path of (file of front document as alias)
                    end try
                end if
            end tell
        end if
        return ""
        """
        guard let script = NSAppleScript(source: source) else { return nil }
        var err: NSDictionary?
        let result = script.executeAndReturnError(&err)
        checkPermissionError(err)
        guard err == nil, let path = result.stringValue, !path.isEmpty else { return nil }
        return path
    }
    
    /// Opens a specific .key file and automatically starts the presentation.
    func openAndPresent(url: URL) {
        // Open the file using default LaunchServices (most reliable)
        let success = NSWorkspace.shared.open(url)
        if !success {
            DispatchQueue.main.async { self.onOpenTimeout?() }
            return
        }
        
        // Poll until Keynote has loaded at least one document, then start it.
        // Retries every 0.5s for up to 10 seconds to handle slow file loads.
        var attempts = 0
        let maxAttempts = 20
        
        func tryStart() {
            guard self.timer != nil else { return } // Abort if user cancelled the process
            
            var targetPath = url.path
            if targetPath.hasSuffix("/") { targetPath.removeLast() }
            
            // Escape quotes and backslashes for AppleScript string literal
            let escapedPath = targetPath.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            
            let startSource = """
                if application id "com.apple.Keynote" is running then
                    tell application id "com.apple.Keynote"
                        set targetPath to "\(escapedPath)"
                        repeat with doc in documents
                            try
                                set docPath to POSIX path of (file of doc as alias)
                                if docPath ends with "/" then
                                    set docPath to text 1 thru -2 of docPath
                                end if
                                if docPath is equal to targetPath then
                                    activate
                                    if (count of slides of doc) > 0 then
                                        set current slide of doc to slide 1 of doc
                                    end if
                                    start doc
                                    if playing is true then
                                        try
                                            show slide 1 of doc
                                        end try
                                    end if
                                    return 1
                                end if
                            end try
                        end repeat
                    end tell
                end if
                return 0
                """
            
            var started = false
            if let script = NSAppleScript(source: startSource) {
                var err: NSDictionary?
                let result = script.executeAndReturnError(&err)
                self.checkPermissionError(err)
                if err == nil {
                    started = result.int32Value == 1
                } else if let err = err {
                    print("AppleScript Auto-Start Error: \(err)")
                }
            }
            
            if !started && attempts < maxAttempts {
                attempts += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    tryStart()
                }
            } else if !started {
                print("openAndPresent: Target Keynote document did not load within 10 seconds.")
                DispatchQueue.main.async {
                    self.onOpenTimeout?()
                }
            }
        }
        
        // Give Keynote a brief head-start before first check
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            tryStart()
        }
    }
    
    // MARK: - Jump to specfic slide
    func jumpToSlide(keynotePath: String, slideNumber: Int) {
        let safePath = keynotePath.replacingOccurrences(of: "\"", with: "\\\"")
        let source = """
            tell application "Keynote"
                if not running then
                    launch
                    delay 1.0 -- Give the app base execution time to start up
                end if
                activate
            end tell
            
            delay 0.5
            
            tell application "Keynote"
                -- Open the file
                try
                    open POSIX file "\(safePath)"
                end try
                
                -- LOOP: Wait up to 3 seconds for Keynote to actually load the document structure
                set attempts to 0
                repeat while (count of documents) is 0 and attempts < 6
                    delay 0.5
                    set attempts to attempts + 1
                end repeat
                
                -- If it still didn't load, stop to avoid a crash
                if (count of documents) is 0 then
                    return "Timeout waiting for document to load."
                end if
                
                -- Now it is safe to grab the document
                set currentDoc to front document
                
                -- LOOP: Wait until the document actually has slides populated
                set slideAttempts to 0
                repeat while (count of slides of currentDoc) is 0 and slideAttempts < 10
                    delay 0.2
                    set slideAttempts to slideAttempts + 1
                end repeat
                
                -- Safety check for the specific slide number
                if (count of slides of currentDoc) < \(slideNumber) then
                    -- Fallback to slide 1 if the requested slide doesn't exist yet
                    set targetSlideNum to 1
                else
                    set targetSlideNum to \(slideNumber)
                end if
                
                -- Set the slide in editing view
                set current slide of currentDoc to slide targetSlideNum of currentDoc
                
                -- Play the slideshow
                start currentDoc
                
                -- Force-jump during live mode
                if playing is true then
                    show slide targetSlideNum of currentDoc
                end if
            end tell
            """
        
        if let script = NSAppleScript(source: source) {
            var err: NSDictionary?
            script.executeAndReturnError(&err)
            checkPermissionError(err)
            if let error = err {
//                onError?(
//                    "Unable to open the Keynote presentation. The file may have been moved, renamed, or is no longer accessible."
//                )
                
                print("AppleScript failed to execute: \(error)")
            }
        }
    }
    
    func stopPresenting() {
        let source = """
            if application id "com.apple.Keynote" is running then
                tell application id "com.apple.Keynote"
                    if (count of documents) > 0 then
                        try
                            tell front document to stop
                        end try
                    end if
                end tell
            end if
            """
        
        if let script = NSAppleScript(source: source) {
            var err: NSDictionary?
            script.executeAndReturnError(&err)
            checkPermissionError(err)
        }
    }
    
    // MARK: - Polling
    
    private func poll() {
        guard let script = slideScript else { return }
        
        var errorDict: NSDictionary?
        let result = script.executeAndReturnError(&errorDict)
        
        if let error = errorDict {
            print("AppleScript Error: \(error)")
            checkPermissionError(error)
        }
        
        guard errorDict == nil, let stringValue = result.stringValue else {
            setInactive()
            return
        }
        
        // Split on the ||| delimiter: "true,3|||/path/to/file.key"
        let sections = stringValue.components(separatedBy: "|||")
        guard sections.count == 2 else { setInactive(); return }
        
        let slideSection = sections[0]
        let docPath = sections[1]
        
        let parts = slideSection.split(separator: ",")
        guard parts.count == 2, let slideNumber = Int(parts[1]) else {
            setInactive()
            return
        }
        
        let playing = parts[0] == "true"
        
        // Update current document path only when we get a real value.
        // During full-screen presentation, Keynote hides documents from AppleScript,
        // so we keep the last known good path rather than wiping it.
        if !docPath.isEmpty {
            currentDocumentPath = docPath
        }
        print("[KeynotePoll] playing=\(playing) slide=\(sections[0]) docPath='\(docPath)' storedPath='\(currentDocumentPath ?? "nil")'")
        
        isKeynoteActive = slideNumber > 0 || playing
        
        // Handle play state change
        if playing != isPlaying {
            isPlaying = playing
            onPlayingStateChange?(playing)
        }
        
        // Handle slide change
        if slideNumber > 0 {
            if let previous = currentSlide, slideNumber != previous {
                currentSlide = slideNumber
                onSlideChange?(slideNumber)
            } else if currentSlide == nil {
                // First detection — record but don't fire onSlideChange
                currentSlide = slideNumber
                onFirstSlideDetected?(slideNumber)
            }
        } else {
            currentSlide = nil
        }
    }
    
    private func setInactive() {
        isKeynoteActive = false
        currentSlide = nil
        if isPlaying {
            isPlaying = false
            onPlayingStateChange?(false)
        }
    }
    
    // MARK: - Helpers
    
    private func checkPermissionError(_ errorDict: NSDictionary?) {
        guard let errorDict = errorDict else { return }
        // -1743 is errAEEventNotPermitted (User denied Apple Events permission)
        if let errorNumber = errorDict[NSAppleScript.errorNumber] as? Int, errorNumber == -1743 {
            DispatchQueue.main.async {
                self.onPermissionDenied?()
            }
        }
    }
}

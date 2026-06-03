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
    
    /// Called on the main actor whenever the slide number changes.
    var onSlideChange: ((Int) -> Void)?
    
    /// Called when Keynote enters or exits presentation mode.
    var onPlayingStateChange: ((Bool) -> Void)?
    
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
                if (count of documents) > 0 then
                    tell front document
                        set currentSlideNum to slide number of current slide
                    end tell
                end if
                return (isPlaying as text) & "," & (currentSlideNum as text)
            end tell
        end if
        return "false,0"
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
    }
    
    // MARK: - Actions
    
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
        }
    }
    
    /// Opens a specific .key file and automatically starts the presentation.
    func openAndPresent(url: URL) {
        // Open the file using default LaunchServices (most reliable)
        NSWorkspace.shared.open(url)
        
        // Poll until Keynote has loaded at least one document, then start it.
        // Retries every 0.5s for up to 10 seconds to handle slow file loads.
        var attempts = 0
        let maxAttempts = 20
        
        func tryStart() {
            let checkSource = """
                if application id "com.apple.Keynote" is running then
                    tell application id "com.apple.Keynote"
                        return (count of documents)
                    end tell
                end if
                return 0
                """
            var docCount = 0
            if let check = NSAppleScript(source: checkSource) {
                var err: NSDictionary?
                let result = check.executeAndReturnError(&err)
                if err == nil { docCount = result.int32Value.signum() > 0 ? 1 : 0 }
            }
            
            if docCount > 0 {
                // Document is ready — activate and start presentation
                let startSource = """
                    tell application id "com.apple.Keynote"
                        activate
                        tell front document to start
                    end tell
                    """
                if let script = NSAppleScript(source: startSource) {
                    var err: NSDictionary?
                    script.executeAndReturnError(&err)
                    if let err = err {
                        print("AppleScript Auto-Start Error: \(err)")
                    }
                }
            } else if attempts < maxAttempts {
                attempts += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    tryStart()
                }
            } else {
                print("openAndPresent: Keynote document did not load within 10 seconds.")
            }
        }
        
        // Give Keynote a brief head-start before first check
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            tryStart()
        }
    }
    
    // MARK: - Polling
    
    private func poll() {
        guard let script = slideScript else { return }
        
        var errorDict: NSDictionary?
        let result = script.executeAndReturnError(&errorDict)
        
        if let error = errorDict {
            print("AppleScript Error: \(error)")
        }
        
        guard errorDict == nil, let stringValue = result.stringValue else {
            setInactive()
            return
        }
        
        let parts = stringValue.split(separator: ",")
        guard parts.count == 2, let slideNumber = Int(parts[1]) else {
            setInactive()
            return
        }
        
        let playing = parts[0] == "true"
        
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
}

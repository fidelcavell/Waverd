import AVFoundation
import SwiftUI
import Combine
import Foundation
import AppKit
import SwiftData
import UniformTypeIdentifiers

enum PermissionType: String {
    case microphone = "Microphone"
    case appleEvents = "Apple Events (Keynote)"
}

@MainActor
final class RecordingViewModel: ObservableObject {
    @Published var isRecording = false
    @Published var isPaused = false
    @Published var isStarting = false
    @Published var isWaitingForKeynote = false
    @Published var countdownText: String?
    @Published var isProcessing = false
    @Published var isLoadingModel = false
    @Published var elapsedTime: TimeInterval = 0
    @Published var transcript = ""
    @Published var wordSegments: [WordSegment] = []
    @Published var fillerEvents: [FillerEvent] = []
    @Published var annotatedTranscript = AnnotatedTranscript()
    @Published var analysis = AnalysisResult()
    @Published var errorMessage: String?
    @Published var deniedPermission: PermissionType?
    @Published var waveformSamples: [Float] = []
    @Published private(set) var presentationTitle = "Master Recording"
    
    /// Set to true by HomeView when the user presses the back button while
    /// a recording is active. RecordingView observes this and shows its
    /// existing deleteConfirmationModal in response.
    @Published var pendingBackNavigation = false
    
    /// Current Keynote slide being monitored. `nil` if Keynote is not active.
    @Published var keynoteSlide: Int? = nil
    
    /// `true` when Keynote is open and being tracked.
    @Published var isKeynoteActive: Bool = false
    
    private let audioEngine = AudioEngine()
    private let whisperRecognizer = WhisperRecognizer.shared
    private let textFillerDetector = FillerWordDetector()
    private let transcriptAnnotationMerger = TranscriptAnnotationMerger()
    private let audioFillerDetector: AudioFillerDetecting = SileroAudioFillerDetector()
    private let gapFillerConfirmer = GapFillerConfirmer()
    private let keynoteMonitor = KeynoteSlideMonitor()
    
    // Retained after stopRecording so the master session's segments are
    // available without re-analyzing.
    private var lastFillerResult: FillerResult?
    
    private static let maxWaveformBars = 60
    
    private var cancellables: Set<AnyCancellable> = []
    private var elapsedTimer: Timer?
    private var startDate: Date?
    
    /// URL of the in-progress audio file, kept so Retry can delete it.
    @Published var pendingAudioURL: URL?
    
    @Published var previewMasterSession: FullAttempt? = nil
    @Published var previewTopics: [SlideAttempt] = []
    private var elapsedTimeAtPause: TimeInterval = 0
    
    /// File path of the Keynote document active when this session started.
    /// Resume is only allowed for the same file.
    @Published private(set) var activeKeynoteFilePath: String? = nil
    
    @Published var transcriptionProgress: Float = 0.0
    
    @Published var isBackgroundProcessing: Bool = false
    
    private var sleepActivity: NSObjectProtocol?
    
    /// Slide-change boundaries recorded during a session.
    /// Each entry marks the elapsed time when the user advanced to a new slide.
    private var chunkBoundaries: [(slide: Int, elapsed: TimeInterval)] = []
    @Published var expectedSlide: Int?
    @Published var expectedFirstSlide: Int?
    @Published var expectedLastSlide: Int?
    
    @Published var activePresentationID: UUID? = nil
    var keynotePath: String? = nil

    /// Filler events collected from segments that ended via pauseRecording().
    /// These are merged with the final segment's events in stopRecordingInternal().
    private var pausedFillerEvents: [FillerEvent] = []

    init() {
        whisperRecognizer.$latestError
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                self?.errorMessage = error
            }
            .store(in: &cancellables)
        
        whisperRecognizer.$transcriptionProgress
            .receive(on: DispatchQueue.main)
            .assign(to: &$transcriptionProgress)
        
        keynoteMonitor.onPermissionDenied = { [weak self] in
            self?.deniedPermission = .appleEvents
            self?.cancelWaiting()
        }
        
        keynoteMonitor.onOpenTimeout = { [weak self] in
            self?.errorMessage = "Keynote is taking longer than expected. Please ensure the file is fully downloaded from iCloud, not password-protected, or try starting it manually."
            self?.cancelWaiting()
        }
        
        audioEngine.onError = { [weak self] error in
            Task { @MainActor in
                self?.pauseRecording()
                self?.errorMessage = error.localizedDescription
            }
        }
    }
    
    // MARK: - Model Preloading
    func preloadModel() async {
        guard !whisperRecognizer.isModelReady else { return }
        isLoadingModel = true
        do {
            try await whisperRecognizer.loadModel()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoadingModel = false
    }
    
    // MARK: - Recording Flow
    func setPresentationTitle(_ title: String) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        presentationTitle = trimmedTitle.isEmpty ? "Master Recording" : trimmedTitle
    }
    
    func configureForMasterSession(title: String) {
        setPresentationTitle(title)
        self.expectedSlide = nil
        self.expectedFirstSlide = nil
        self.expectedLastSlide = nil
        self.keynotePath = nil
        self.activeKeynoteFilePath = nil
        self.activePresentationID = UUID() // Generate immediately so navigation works
    }
    
    func configureForPractice(presentationID: UUID?, slide: Int?, keynotePath: String?, firstSlide: Int? = nil, lastSlide: Int? = nil) {
        print("DEBUG: configureForPractice called with presentationID=\(String(describing: presentationID)), slide=\(String(describing: slide)), firstSlide=\(String(describing: firstSlide)), lastSlide=\(String(describing: lastSlide))")
        if let s = slide {
            setPresentationTitle("Practice Slide \(s)")
        } else {
            setPresentationTitle("Full Presentation Practice")
        }
        self.activePresentationID = presentationID
        self.expectedSlide = slide
        self.expectedFirstSlide = firstSlide
        self.expectedLastSlide = lastSlide
        self.keynotePath = keynotePath
        self.activeKeynoteFilePath = keynotePath
    }
    
    
    func startRecordingFlow() {
        guard !isBackgroundProcessing else { return }
        
        if AppState.shared.isRecordingActive {
            errorMessage = "A recording is already active in another window."
            return
        }
        
        // Clear any stale state
        self.keynoteMonitor.reset()
        
        // Force stop any background or zombie presentations
        // This ensures we don't instantly start recording if Keynote
        // was stuck in a playing state from a previous session.
        self.keynoteMonitor.stopPresentation()
        
        self.isWaitingForKeynote = true
        AppState.shared.isRecordingActive = true
        
        if let path = keynotePath {
            self.activeKeynoteFilePath = path
        }
        
        self.keynoteMonitor.onPlayingStateChange = { [weak self] isPlaying in
            guard let self = self else { return }
            if self.isWaitingForKeynote && isPlaying {
                let pollPath = self.keynoteMonitor.currentDocumentPath
                let fallbackPath = self.keynoteMonitor.getCurrentDocumentPath()
                
                print("[KeynoteTrack] isPlaying fired.")
                print("[KeynoteTrack]   pollPath     = \(pollPath ?? "nil")")
                print("[KeynoteTrack]   fallbackPath = \(fallbackPath ?? "nil")")
                print("[KeynoteTrack]   activeKeynoteFilePath = \(self.activeKeynoteFilePath ?? "nil")")
                
                // For a new presentation, we must wait until the user selects a file
                // and activeKeynoteFilePath is set.
                guard let active = self.activeKeynoteFilePath else {
                    print("[KeynoteTrack]   BLOCKED - activeKeynoteFilePath is nil (No file selected yet).")
                    return
                }
                
                // If Keynote provides a path, make sure it matches the active one.
                if let currentRaw = pollPath ?? fallbackPath {
                    var current = currentRaw
                    if current.hasSuffix("/") { current.removeLast() }
                    var act = active
                    if act.hasSuffix("/") { act.removeLast() }
                    
                    if current != act {
                        print("[KeynoteTrack] WARNING - path mismatch. active: \(act), current: \(current). Proceeding anyway.")
                    }
                }
                
                print("[KeynoteTrack] ALLOWED - path matches or no path provided by Keynote. Starting recording.")
                self.isWaitingForKeynote = false
                Task {
                    await self.runCountdown {
                        await self.startRecording()
                    }
                }
            } else if !isPlaying && self.isRecording {
                self.pauseRecording()
            }
        }
        
        self.keynoteMonitor.start()
    }
    
    func handleOpenKeynoteAction() {
        if let path = keynotePath, let slide = expectedSlide {
            let url = URL(fileURLWithPath: path)
            NSWorkspace.shared.open(url)
            self.keynoteMonitor.jumpToSlide(keynotePath: path, slideNumber: slide)
        } else if let path = keynotePath, let firstSlide = expectedFirstSlide {
            let url = URL(fileURLWithPath: path)
            NSWorkspace.shared.open(url)
            self.keynoteMonitor.jumpToSlide(keynotePath: path, slideNumber: firstSlide)
        } else if let path = activeKeynoteFilePath {
            let url = URL(fileURLWithPath: path)
            self.keynoteMonitor.stopPresentation()
            self.keynoteMonitor.openAndPresent(url: url)
        } else {
            openKeynoteFilePicker()
        }
    }
    
    func openKeynoteFilePicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.presentation]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canCreateDirectories = false
        panel.title = "Select a Keynote Presentation"
        
        let response = panel.runModal()
        if response == .OK, let url = panel.url {
            var selectedPath = url.path
            if selectedPath.hasSuffix("/") { selectedPath.removeLast() }
            self.activeKeynoteFilePath = selectedPath
            
            // Force stop any currently active presentation before opening the new file
            self.keynoteMonitor.stopPresentation()
            self.keynoteMonitor.openAndPresent(url: url)
        }
    }
    
    func cancelWaiting() {
        isWaitingForKeynote = false
        AppState.shared.isRecordingActive = false
        keynoteMonitor.reset()
        
        if let path = activeKeynoteFilePath {
            keynoteMonitor.restoreDocumentPath(path)
        }
        
        // If we have an active audio file, we were trying to resume.
        // Go back to the paused state so the session isn't lost.
        if pendingAudioURL != nil {
            isPaused = true
        } else {
            AppState.shared.isRecordingActive = false
        }
    }
    
    func resumeRecording() {
        guard isPaused else { return }
        
        if let active = activeKeynoteFilePath, !FileManager.default.fileExists(atPath: active) {
            errorMessage = "The Keynote file has been moved or deleted. Please restore it to its original location to resume."
            return
        }
        
        isPaused = false
        
        if let path = activeKeynoteFilePath {
            keynoteMonitor.restoreDocumentPath(path)
        }
        
        // Go back to waiting — do NOT discard or reset anything.
        // The same audio file, transcript, and timer will continue.
        isWaitingForKeynote = true
        keynoteMonitor.onPlayingStateChange = { [weak self] isPlaying in
            guard let self = self else { return }
            if self.isWaitingForKeynote && isPlaying {
                let currentPathRaw = self.keynoteMonitor.currentDocumentPath ?? self.keynoteMonitor.getCurrentDocumentPath()
                let resolvedPathRaw = currentPathRaw ?? self.activeKeynoteFilePath
                
                print("[KeynoteTrack] Resume - isPlaying fired.")
                print("[KeynoteTrack]   currentDocumentPath = \(self.keynoteMonitor.currentDocumentPath ?? "nil")")
                print("[KeynoteTrack]   fallbackPath = \(currentPathRaw ?? "nil")")
                print("[KeynoteTrack]   activeKeynoteFilePath = \(self.activeKeynoteFilePath ?? "nil")")
                
                guard let active = self.activeKeynoteFilePath else {
                    print("[KeynoteTrack]   BLOCKED — activeKeynoteFilePath is nil.")
                    return
                }
                
                if let resolvedPath = resolvedPathRaw {
                    var current = resolvedPath
                    if current.hasSuffix("/") { current.removeLast() }
                    var act = active
                    if act.hasSuffix("/") { act.removeLast() }
                    
                    if current != act {
                        print("[KeynoteTrack] WARNING — path mismatch. active: \(act), current: \(current). Proceeding anyway due to AppleScript unreliability.")
                    }
                }
                
                print("[KeynoteTrack]   ALLOWED. Resuming capture.")
                print("[KeynoteTrack]   ALLOWED — same file, resuming capture.")
                self.isWaitingForKeynote = false
                Task {
                    await self.runCountdown {
                        await self.actuallyResumeCapture()
                    }
                }
            } else if !isPlaying && self.isRecording {
                self.pauseRecording()
            }
        }
        
        if let path = activeKeynoteFilePath {
            keynoteMonitor.jumpToSlide(keynotePath: path, slideNumber: self.keynoteSlide ?? 1)
        }
        
        keynoteMonitor.start()
    }
    
    func resumeSlideLevelRecording(keynotePath: String, slideNumber: Int) {
        guard isPaused else { return }
        isPaused = false
        
        if let path = activeKeynoteFilePath {
            keynoteMonitor.restoreDocumentPath(path)
        }
        
        isWaitingForKeynote = true
        
        keynoteMonitor.onPlayingStateChange = { [weak self] isPlaying in
            guard let self = self else { return }
            if self.isWaitingForKeynote && isPlaying {
                let currentPath = self.keynoteMonitor.currentDocumentPath
                print("[KeynoteTrack] Resume - isPlaying fired.")
                print("[KeynoteTrack]   currentDocumentPath = \(currentPath ?? "nil")")
                print("[KeynoteTrack]   activeKeynoteFilePath = \(self.activeKeynoteFilePath ?? "nil")")
                // Nil-safe: if we never captured a path, block resume entirely.
                // If we did capture one, only allow the same file.
                guard let active = self.activeKeynoteFilePath else {
                    print("[KeynoteTrack]   BLOCKED — activeKeynoteFilePath is nil.")
                    // Wrong or unknown file — keep waiting
                    return
                }
                
                if let currentPath = currentPath {
                    var current = currentPath
                    if current.hasSuffix("/") { current.removeLast() }
                    var act = active
                    if act.hasSuffix("/") { act.removeLast() }
                    
                    if current != act {
                        print("[KeynoteTrack] WARNING — path mismatch. active: \(act), current: \(current). Proceeding anyway due to AppleScript unreliability.")
                    }
                }
                
                print("[KeynoteTrack]   ALLOWED. Resuming capture.")
                print("[KeynoteTrack]   ALLOWED — same file, resuming capture.")
                self.isWaitingForKeynote = false
                
                Task {
                    await self.runCountdown {
                        await self.actuallyResumeCapture()
                    }
                }
            } else if !isPlaying && self.isRecording {
                self.pauseRecording()
            }
        }
        keynoteMonitor.jumpToSlide(keynotePath: keynotePath, slideNumber: slideNumber)
        
        keynoteMonitor.start()
    }
    
    private func runCountdown(then action: @escaping () async -> Void) async {
        print("[Countdown] Starting runCountdown...")
        let texts = ["3", "2", "1", "Start!"]
        for text in texts {
            print("[Countdown] Emitting: \(text)")
            self.countdownText = text
            
            if text == "Start!" {
                NSSound(named: "Glass")?.play()
            } else {
                NSSound(named: "Tink")?.play()
            }
            
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            
            // Abort if Keynote stopped playing during the countdown
            if !self.keynoteMonitor.isPlaying {
                print("[Countdown] Keynote stopped playing. Aborting countdown.")
                self.countdownText = nil
                return
            }
        }
        print("[Countdown] Finished countdown. Starting capture...")
        self.countdownText = nil
        await action()
    }
    
    private func actuallyResumeCapture() async {
        guard !isRecording, !isStarting else { return }
        
        if let url = pendingAudioURL, !FileManager.default.fileExists(atPath: url.path) {
            errorMessage = "The audio file was moved or deleted. Cannot resume recording."
            cancelAndDiscard()
            return
        }
        
        isStarting = true
        
        sleepActivity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleSystemSleepDisabled],
            reason: "Recording Presentation Coach"
        )
        
        do {
            audioFillerDetector.start()
            try audioEngine.resumeCapture()
            
            resumeElapsedTimer()
            startKeynoteMonitoring()
            isRecording = true
        } catch {
            errorMessage = error.localizedDescription
            isPaused = true
        }
        isStarting = false
    }
    
    func startRecording() async {
        guard !isBackgroundProcessing else { return }
        guard !isRecording, !isStarting else { return }
        isStarting = true
        
        sleepActivity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleSystemSleepDisabled],
            reason: "Recording Presentation Coach"
        )
        
        do {
            try await AudioEngine.requestMicrophoneAccess()
            
            resetSessionState()
            try whisperRecognizer.start()
            audioFillerDetector.start()
            
            let recognizer = whisperRecognizer
            let detector = audioFillerDetector
            audioEngine.addBufferHandler { [weak recognizer] event in
                recognizer?.append(event.buffer)
            }
            audioEngine.addBufferHandler { event in
                detector.process(event)
            }
            audioEngine.addBufferHandler { [weak self] event in
                let rms = Self.rms(buffer: event.buffer)
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.waveformSamples.append(rms)
                    if self.waveformSamples.count > Self.maxWaveformBars {
                        self.waveformSamples.removeFirst(
                            self.waveformSamples.count - Self.maxWaveformBars
                        )
                    }
                }
            }
            
            startDate = Date()
            try audioEngine.start()
            startElapsedTimer()
            startKeynoteMonitoring()
            
            isRecording = true
        } catch let error as AudioEngineError where error == .microphoneDenied {
            _ = await stopRuntime()
            deniedPermission = .microphone
        } catch {
            _ = await stopRuntime()
            errorMessage = error.localizedDescription
        }
        
        isStarting = false
    }
    
    // MARK: - Pause / Resume / Discard
    func pauseRecording() {
        print("[Start Pause recording]")
        guard isRecording else { return }
        isRecording = false
        isPaused = true
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        elapsedTimeAtPause = elapsedTime   // accumulate across segments
        audioEngine.pauseCapture()
        let segmentFillerEvents = audioFillerDetector.stop()
        pausedFillerEvents.append(contentsOf: segmentFillerEvents)
        keynoteMonitor.reset()
        
        if let path = activeKeynoteFilePath {
            keynoteMonitor.restoreDocumentPath(path)
        }
        pendingAudioURL = audioEngine.currentFileURL
        
        if let activity = sleepActivity {
            ProcessInfo.processInfo.endActivity(activity)
            sleepActivity = nil
        }
        
        print("[End Pause recording]")
    }
    
    /// Discards any active or waiting recording regardless of current state.
    /// Handles both `isPaused` and `isWaitingForKeynote` states so callers
    /// don't need to branch on the state themselves.
    func cancelAndDiscard() {
        self.isWaitingForKeynote = false
        self.isRecording = false
        self.isStarting = false
        self.isPaused = false
        AppState.shared.isRecordingActive = false
        
        if let activity = sleepActivity {
            ProcessInfo.processInfo.endActivity(activity)
            sleepActivity = nil
        }
        
        Task { @MainActor in
            // Stop engine first so no more buffers are written
            self.audioEngine.stop()
            // Reset whisper before awaiting stopRuntime to cleanly abort any pending transcription
            self.whisperRecognizer.reset()
            
            _ = await self.stopRuntime()
            
            self.keynoteMonitor.reset()
            self.activeKeynoteFilePath = nil
            if let url = self.pendingAudioURL {
                try? FileManager.default.removeItem(at: url)
            }
            self.pendingAudioURL = nil
            self.audioFillerDetector.reset()
            self.pausedFillerEvents.removeAll()
            self.resetSessionState()
        }
    }
    
    func processInBackground(modelContainer: ModelContainer) {
        isBackgroundProcessing = true
        
        Task {
            if let (masterSession, slideSessions) = await stopRecordingInternal() {
                let targetID = self.activePresentationID
                print("DEBUG: processInBackground started. targetID: \(String(describing: targetID))")
                
                Task.detached {
                    let bgContext = ModelContext(modelContainer)
                    
                    var presentation: PresentationSession
                    
                    if let id = targetID {
                        print("DEBUG: Searching for existing PresentationSession with ID: \(id)")
                        // Attempt to fetch existing PresentationSession
                        let descriptor = FetchDescriptor<PresentationSession>(predicate: #Predicate { $0.id == id })
                        if let existing = try? bgContext.fetch(descriptor).first {
                            print("DEBUG: Found existing PresentationSession! Title: \(existing.title)")
                            presentation = existing
                            
                            // Update existing presentation's path if it was previously empty
                            if presentation.keynotePath.isEmpty, let finalPath = masterSession.presentation?.keynotePath, !finalPath.isEmpty {
                                presentation.keynotePath = finalPath
                            }
                            
                            // Update existing presentation's title if needed
                            if let finalTitle = masterSession.presentation?.title, !finalTitle.isEmpty, presentation.title.isEmpty || presentation.title == "New Presentation" {
                                presentation.title = finalTitle
                            }
                            
                            // Update slide bounds if they are uninitialized or we explored further
                            if let newFirst = masterSession.presentation?.firstSlide, presentation.firstSlide == 1 || newFirst < presentation.firstSlide {
                                presentation.firstSlide = newFirst
                            }
                            if let newLast = masterSession.presentation?.lastSlide, presentation.lastSlide == 1 || newLast > presentation.lastSlide {
                                presentation.lastSlide = newLast
                            }
                        } else {
                            print("DEBUG: Warning - Existing PresentationSession NOT found. Falling back to creating a new one.")
                            // Fallback if not found for some reason
                            let first = masterSession.presentation?.firstSlide ?? 1
                            let last = masterSession.presentation?.lastSlide ?? 1
                            presentation = PresentationSession(
                                id: id,
                                title: masterSession.presentation?.title ?? "",
                                keynotePath: masterSession.presentation?.keynotePath ?? "",
                                firstSlide: first,
                                lastSlide: last
                            )
                            bgContext.insert(presentation)
                        }
                    } else {
                        print("DEBUG: No targetID. Creating a NEW PresentationSession.")
                        // Create NEW PresentationSession
                        let first = masterSession.presentation?.firstSlide ?? 1
                        let last = masterSession.presentation?.lastSlide ?? 1
                        presentation = PresentationSession(
                            title: masterSession.presentation?.title ?? "",
                            keynotePath: masterSession.presentation?.keynotePath ?? "",
                            firstSlide: first,
                            lastSlide: last
                        )
                        bgContext.insert(presentation)
                    }
                    
                    masterSession.presentation = presentation
                    bgContext.insert(masterSession)
                    
                    for slide in slideSessions {
                        slide.parentFullAttempt = masterSession
                        slide.parentPresentation = presentation
                        bgContext.insert(slide)
                    }
                    
                    do {
                        try bgContext.save()
                    } catch {
                        print("DEBUG: Failed to save background sessions: \(error)")
                    }
                    
                    // Trigger Thumbnail Extraction
                    if !presentation.keynotePath.isEmpty {
                        await KeynoteThumbnailExtractor.shared.extractThumbnails(for: presentation.id, keynotePath: presentation.keynotePath)
                    }
                    
                    await MainActor.run {
                        self.isBackgroundProcessing = false
                    }
                }
            } else {
                await MainActor.run {
                    self.isBackgroundProcessing = false
                }
            }
        }
    }
    
    private func stopRecordingInternal() async -> (FullAttempt, [SlideAttempt])? {
        guard isPaused else { return nil }
        isPaused = false
        isProcessing = true
        defer {
            isProcessing = false
        }
        
        keynoteMonitor.reset()
        
        if let activity = sleepActivity {
            ProcessInfo.processInfo.endActivity(activity)
            sleepActivity = nil
        }
        
        // Close the audio file and finalize Whisper transcription
        audioEngine.stop()
        let recordingURL = audioEngine.finishedFileURL
        
        if let url = recordingURL, !FileManager.default.fileExists(atPath: url.path) {
            errorMessage = "The audio file was moved or deleted. Cannot save the session."
            cancelAndDiscard()
            return nil
        }
        
        pendingAudioURL = nil
        await whisperRecognizer.stop()
        let lastSegmentFillerEvents = audioFillerDetector.stop()
        // Merge events from all pause segments with the final segment
        let detectedFillerEvents = (pausedFillerEvents + lastSegmentFillerEvents)
            .sorted { $0.start < $1.start }
        pausedFillerEvents.removeAll()
        
        transcript = whisperRecognizer.transcript
        wordSegments = whisperRecognizer.wordSegments
        fillerEvents = detectedFillerEvents
        annotatedTranscript = AnnotatedTranscript(
            segments: whisperRecognizer.transcriptSegments,
            fillerEvents: detectedFillerEvents
        )
        refreshNLP(with: detectedFillerEvents)

        // ── Second-pass gap confirmation ───────────────────────────────────
        // Re-runs Silero VAD on the actual audio for each suspicious gap to
        // distinguish genuine hesitation sounds from natural breath pauses.
        let secondPassResult: SecondPassResult
        if let audioURL = recordingURL {
            secondPassResult = await gapFillerConfirmer.run(
                audioURL: audioURL,
                wordSegments: wordSegments,
                existingFillerEvents: detectedFillerEvents
            )
        } else {
            secondPassResult = .empty
        }

        let finishedTranscript = transcript
        let finishedAnalysis = analysis
        let finishedDuration = elapsedTime
        let finishedStartDate = startDate ?? Date()
        let finishedTitle = presentationTitle
        let masterSegments = lastFillerResult.map {
            transcriptAnnotationMerger.merge(
                textResult: $0,
                wordSegments: wordSegments,
                audioEvents: detectedFillerEvents,
                secondPass: secondPassResult
            )
        } ?? []
        let injectedFillerCount = masterSegments.filter { $0.word == "[filler]" }.count
        let injectedPauseCount = masterSegments.filter { $0.word == "[pause]" }.count
        
        let fullAnnotatedTranscript = masterSegments.map { $0.word }.joined(separator: " ")
        
        let finalKeynotePath = self.keynotePath ?? self.activeKeynoteFilePath ?? keynoteMonitor.currentDocumentPath ?? keynoteMonitor.getCurrentDocumentPath() ?? ""
        // MARK: - Debug: Finished Transcript Summary
        print("╔══════════════════════════════════════════════════════╗")
        print("║          [RecordingVM] FINISHED TRANSCRIPT           ║")
        print("╚══════════════════════════════════════════════════════╝")
        print("[RecordingVM] 📝 Title           : \(finishedTitle)")
        print("[RecordingVM] 📅 Keynote Path       : \(finalKeynotePath)")
        print("[RecordingVM] ⏱  Duration         : \(String(format: "%.1f", finishedDuration))s")
        print("[RecordingVM] 📖 Word Segments    : \(wordSegments.count)")
        print("[RecordingVM] 🤫 Audio Fillers    : \(detectedFillerEvents.count)")
        print("[RecordingVM] 🔍 NLP Filler Count : \(finishedAnalysis.fillerCount)")
        print("[RecordingVM] 🧩 Injected Fillers : \(injectedFillerCount)")
        print("[RecordingVM] 🧩 Injected Pauses : \(injectedPauseCount)")
        print("[RecordingVM] 🔢 Total Words      : \(finishedAnalysis.totalWords)")
        print("[RecordingVM] 🗂  Master Segments  : \(masterSegments.count)")
        print("[RecordingVM] 📜 Raw Transcript (\(finishedTranscript.count) chars):")
        print("─────────────────────────────────────────────────────")
        print(finishedTranscript.isEmpty ? "(empty)" : finishedTranscript)
        print("─────────────────────────────────────────────────────")
        print("[RecordingVM] 📜 Annotated Transcript (\(fullAnnotatedTranscript.count) chars):")
        print("─────────────────────────────────────────────────────")
        print(fullAnnotatedTranscript.isEmpty ? "(empty)" : fullAnnotatedTranscript)
        print("═════════════════════════════════════════════════════")
        
        let masterSession = FullAttempt(
            date: finishedStartDate,
            duration: finishedDuration,
            transcript: finishedTranscript,
            fillerCount: finishedAnalysis.fillerCount + injectedFillerCount,
            totalWords: finishedAnalysis.totalWords,
            highlightedSegments: masterSegments,
            fillerEvents: detectedFillerEvents,
            audioFileURL: recordingURL
        )
        let tempPresentation = PresentationSession(title: finishedTitle, keynotePath: finalKeynotePath)
        // Calculate the range of slides covered during this master session
        let initialSlide = chunkBoundaries.map { $0.slide }.min() ?? keynoteSlide ?? 1
        let maxSlideReached = chunkBoundaries.map { $0.slide }.max() ?? keynoteSlide ?? 1
        print("DEBUG: stopRecordingInternal boundaries -> initialSlide: \(initialSlide), maxSlideReached: \(maxSlideReached)")
        
        tempPresentation.firstSlide = expectedFirstSlide ?? initialSlide
        tempPresentation.lastSlide = expectedLastSlide ?? maxSlideReached
        print("DEBUG: tempPresentation set to firstSlide: \(tempPresentation.firstSlide), lastSlide: \(tempPresentation.lastSlide)")
        masterSession.presentation = tempPresentation
        
        guard masterSession.duration > 1 || !masterSession.transcript.isEmpty else { return nil }
        
        // Build per-slide topic sessions from chunk boundaries
        let topicSessions = await buildTopicSessions(
            master: masterSession,
            words: wordSegments,
            boundaries: chunkBoundaries,
            totalDuration: finishedDuration,
            fillerEvents: detectedFillerEvents
        )
        
        keynoteMonitor.reset()
        chunkBoundaries.removeAll()
        activeKeynoteFilePath = nil
        
        // Reset VM state so a subsequent session starts completely clean.
        // We reset presentationTitle explicitly here (after finishedTitle was
        // already captured above) rather than inside resetSessionState(), because
        // resetSessionState() is also called at the start of startRecording() and
        // would wipe out the title the user just entered.
        resetSessionState()
        presentationTitle = "Master Recording"
        AppState.shared.isRecordingActive = false
        
        return (masterSession, topicSessions)
    }
    
    func cancelRecording() async {
        guard isRecording || isStarting || isPaused else { return }
        isRecording = false
        isStarting = false
        isPaused = false
        activeKeynoteFilePath = nil
        pendingAudioURL = nil
        keynoteMonitor.reset()
        _ = await stopRuntime()
    }
    
    // MARK: - Keynote monitoring
    private func startKeynoteMonitoring() {
        keynoteMonitor.onSlideChange = { [weak self] slide in
            guard let self else { return }
            
            print("DEBUG: onSlideChange triggered with slide: \(slide)")
            print("DEBUG: Current limits -> expectedSlide: \(String(describing: self.expectedSlide)), expectedLastSlide: \(String(describing: self.expectedLastSlide))")
            
            if let expected = self.expectedSlide, slide != expected {
                print("DEBUG: Triggering early stop because slide (\(slide)) != expectedSlide (\(expected))")
                // The user changed the slide when they were only supposed to practice one slide.
                self.keynoteSlide = expected
                self.pauseRecording()
                self.keynoteMonitor.stopPresenting()
                return
            }
            
            if let last = self.expectedLastSlide, slide > last {
                print("DEBUG: Triggering early stop because slide (\(slide)) > expectedLastSlide (\(last))")
                // Exceeded the last slide of the full presentation
                self.keynoteSlide = last
                self.pauseRecording()
                self.keynoteMonitor.stopPresenting()
                return
            }
            
            if let first = self.expectedFirstSlide, slide < first {
                print("DEBUG: Triggering early stop because slide (\(slide)) < expectedFirstSlide (\(first))")
                // Went before the first slide of the full presentation
                self.keynoteSlide = first
                self.pauseRecording()
                self.keynoteMonitor.stopPresenting()
                return
            }
            // Compensate for Keynote AppleScript polling delay (0.5s interval)
            // The user presses "Next Slide", but AppleScript detects it ~0.4s later.
            let rawElapsed = self.elapsedTime
            let elapsed = max(0, rawElapsed - 0.4)
            self.chunkBoundaries.append((slide: slide, elapsed: elapsed))
            self.keynoteSlide = slide
        }
        keynoteMonitor.onFirstSlideDetected = { [weak self] slide in
            guard let self else { return }
            print("DEBUG: onFirstSlideDetected triggered with slide: \(slide)")
            if self.chunkBoundaries.isEmpty {
                self.chunkBoundaries.append((slide: slide, elapsed: self.elapsedTime))
            }
        }
        keynoteMonitor.start()
        
        if let initial = keynoteMonitor.currentSlide, self.chunkBoundaries.isEmpty {
            print("DEBUG: Capturing initial slide \(initial) immediately after Keynote monitor start.")
            self.chunkBoundaries.append((slide: initial, elapsed: self.elapsedTime))
        }
        
        // Reflect Keynote active state in the UI via a polling observation
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            guard self.isRecording else { timer.invalidate(); return }
            self.isKeynoteActive = self.keynoteMonitor.isKeynoteActive
            self.keynoteSlide = self.keynoteMonitor.currentSlide
        }
    }
    
    // MARK: - Chunking
    /// Splits the master word segments into one `SpeechSession` per slide.
    private func buildTopicSessions(
        master: FullAttempt,
        words: [WordSegment],
        boundaries: [(slide: Int, elapsed: TimeInterval)],
        totalDuration: TimeInterval,
        fillerEvents: [FillerEvent]
    ) async -> [SlideAttempt] {
        var windows: [(slide: Int, start: TimeInterval, end: TimeInterval)] = []
        
        if boundaries.isEmpty {
            // No slide changes occurred. The entire session is one slide.
            let singleSlide = self.keynoteSlide ?? 1
            windows.append((slide: singleSlide, start: 0, end: totalDuration))
        } else {
            // Build time windows: [0 → first change), [first → second), …, [last → end]
            // Slide before first change (slide 1, from time 0)
            let firstBoundary = boundaries[0]
            if firstBoundary.elapsed > 0 {
                windows.append((
                    slide: (firstBoundary.slide - 1).clamped(to: 1...Int.max),
                    start: 0,
                    end: firstBoundary.elapsed
                ))
            }
            
            // Middle + final windows
            for i in 0 ..< boundaries.count {
                let start = boundaries[i].elapsed
                let end   = i + 1 < boundaries.count ? boundaries[i + 1].elapsed : totalDuration
                windows.append((slide: boundaries[i].slide, start: start, end: end))
            }
        }
        
        var topicSessions: [SlideAttempt] = []
        
        for (index, window) in windows.enumerated() {
            // Use midpoint of the word to determine which chunk it belongs to.
            // This fixes Whisper's tendency to stretch timestamps backward across silences.
            let chunkWords = words
                .filter {
                    let mid = ($0.start + $0.end) / 2
                    return mid >= window.start && mid < window.end
                }
                .map { $0.shifted(by: window.start) }
            let chunkText  = chunkWords.map(\.word).joined(separator: " ")
            
            // Filter filler events using midpoint
            let chunkFillers = fillerEvents
                .filter {
                    let mid = ($0.start + $0.end) / 2
                    return mid >= window.start && mid < window.end
                }
                .map { $0.shifted(by: window.start) }
            
            // Run NLP on the chunk (for text-based filler count and total words)
            let chunkResult = textFillerDetector.analyze(
                chunkText,
                wordSegments: chunkWords,
                audioEvents: chunkFillers
            )
            
            // Extract segments directly from the master session to guarantee 100% consistency
            let chunkSegmentsRaw = master.highlightedSegments.filter { seg in
                let s = seg.start ?? window.start
                let e = seg.end ?? s
                let mid = (s + e) / 2
                return mid >= window.start && mid < window.end
            }
            
            let chunkSegments = chunkSegmentsRaw.map { seg -> HighlightedSegment in
                var newSeg = seg
                if let s = seg.start { newSeg.start = max(0, s - window.start) }
                if let e = seg.end { newSeg.end = max(0, e - window.start) }
                return newSeg
            }
            
            // Trim audio for this topic chunk
            var chunkAudioURL: URL? = nil
            if let masterURL = master.audioFileURL {
                chunkAudioURL = try? await AudioTrimmer.trim(sourceURL: masterURL, start: window.start, end: window.end)
            }
            
            let chunkInjectedFillerCount = chunkSegments.filter { $0.word == "[filler]" }.count
            let chunkInjectedPauseCount = chunkSegments.filter { $0.word == "[pause]" }.count
            
            let topicSession = SlideAttempt(
                slideNumber: window.slide,
                date: master.date,
                duration: window.end - window.start,
                transcript: chunkText,
                fillerCount: chunkResult.fillerCount + chunkInjectedFillerCount,
                totalWords: chunkResult.totalWords,
                highlightedSegments: chunkSegments,
                fillerEvents: chunkFillers,
                audioFileURL: chunkAudioURL
            )
            
            let annotatedChunkText = chunkSegments.map { $0.word }.joined(separator: " ")
            
            // Debug Logs for per-slide filler tracking
            print("┌─────────────────────────────────────────────────────┐")
            print("│   [Slide \(window.slide)] FILLER DETECTION DEBUG")
            print("├─────────────────────────────────────────────────────┤")
            print("│ NLP Text Fillers    : \(chunkResult.fillerCount)")
            print("│ Audio VAD Fillers   : \(chunkInjectedFillerCount)")
            print("│ Audio VAD Pauses    : \(chunkInjectedPauseCount)")
            print("│ Total Recorded      : \(chunkResult.fillerCount + chunkInjectedFillerCount)")
            print("├─────────────────────────────────────────────────────┤")
            print("│ 📜 Raw Transcript:")
            print("│ \(chunkText.isEmpty ? "(empty)" : chunkText)")
            print("├─────────────────────────────────────────────────────┤")
            print("│ 📜 Annotated Transcript:")
            print("│ \(annotatedChunkText.isEmpty ? "(empty)" : annotatedChunkText)")
            print("└─────────────────────────────────────────────────────┘")
            
            topicSessions.append(topicSession)
        }
        
        return topicSessions
    }
    
    // MARK: - Private helpers
    private func startElapsedTimer() {
        elapsedTimer?.invalidate()
        let capturedStart = startDate
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let startDate = capturedStart else { return }
            self.elapsedTime = Date().timeIntervalSince(startDate)
        }
    }
    
    private func resumeElapsedTimer() {
        elapsedTimer?.invalidate()
        let base = elapsedTimeAtPause
        let resumeDate = Date()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.elapsedTime = base + Date().timeIntervalSince(resumeDate)
        }
    }
    
    private func refreshNLP(with audioEvents: [FillerEvent]) {
        let result = textFillerDetector.analyze(transcript, wordSegments: wordSegments, audioEvents: audioEvents)
        lastFillerResult = result
        analysis = AnalysisResult(
            fillerCount: result.fillerCount,
            totalWords: result.totalWords
        )
    }
    
    private func resetSessionState() {
        elapsedTime = 0
        elapsedTimeAtPause = 0
        // Note: activeKeynoteFilePath is NOT cleared here — it must persist
        // through startRecording() so Resume can verify the same file.
        transcript = ""
        wordSegments = []
        fillerEvents = []
        annotatedTranscript = AnnotatedTranscript()
        analysis = AnalysisResult()
        lastFillerResult = nil
        waveformSamples = []
        chunkBoundaries = []
        keynoteSlide = nil
        isKeynoteActive = false
        isWaitingForKeynote = false
        // NOTE: presentationTitle is intentionally NOT reset here.
        // This function is called from startRecording() which runs AFTER
        // setPresentationTitle(), so resetting here would wipe the user's input.
        // Title is reset explicitly in stopRecording() once finishedTitle is captured.
        audioFillerDetector.reset()
        pausedFillerEvents.removeAll()
        whisperRecognizer.reset()
    }
    
    private static func rms(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }
        let channel = channelData[0]
        var sum: Float = 0
        for i in 0 ..< frameLength { sum += channel[i] * channel[i] }
        return (sum / Float(frameLength)).squareRoot()
    }
    
    private func stopRuntime() async -> [FillerEvent] {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        audioEngine.stop()
        let detectedFillerEvents = audioFillerDetector.stop()
        await whisperRecognizer.stop()
        return detectedFillerEvents
    }
    
}

// MARK: - Comparable clamping helper
private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

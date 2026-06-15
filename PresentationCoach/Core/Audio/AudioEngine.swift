import AVFoundation
import Foundation

struct AudioBufferEvent {
    let buffer: AVAudioPCMBuffer
    let startTime: TimeInterval
    let duration: TimeInterval
    let sampleRate: Double

    var endTime: TimeInterval {
        startTime + duration
    }
}

enum AudioEngineError: LocalizedError {
    case microphoneDenied
    case microphoneDisconnected
    case diskSpaceFull

    var errorDescription: String? {
        switch self {
        case .microphoneDenied:
            return "Microphone permission is required for live coaching."
        case .microphoneDisconnected:
            return "Your microphone was disconnected. Recording has been paused."
        case .diskSpaceFull:
            return "Your Mac is running out of disk space. Recording has been paused to prevent data loss."
        }
    }
}

final class AudioEngine {
    private let engine = AVAudioEngine()
    private let bufferSize: AVAudioFrameCount = 4096

    private var bufferHandlers: [UUID: (AudioBufferEvent) -> Void] = [:]
    private let handlersLock = NSLock()
    private let frameCountLock = NSLock()
    private var capturedFrameCount: AVAudioFramePosition = 0
    
    var onError: ((AudioEngineError) -> Void)?

    init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleConfigurationChange),
            name: .AVAudioEngineConfigurationChange,
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func handleConfigurationChange() {
        // If engine stops unexpectedly due to route change (e.g., mic unplugged)
        if !engine.isRunning {
            DispatchQueue.main.async {
                self.onError?(.microphoneDisconnected)
            }
        }
    }

    // MARK: - Audio file recording

    /// The audio file that is currently open for writing.
    /// Stays open across pause/resume so the recording is one continuous file.
    private var audioFile: AVAudioFile?

    /// URL of the open (or most recently closed) audio file.
    var currentFileURL: URL? { audioFile?.url }

    /// Set after stop() — URL of the finished, closed recording file.
    private(set) var finishedFileURL: URL?

    // MARK: - Microphone access

    static func requestMicrophoneAccess() async throws {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        if status == .denied || status == .restricted {
            throw AudioEngineError.microphoneDenied
        }
        
        if status == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            if !granted {
                throw AudioEngineError.microphoneDenied
            }
        }
    }

    // MARK: - Buffer handlers

    @discardableResult
    func addBufferHandler(_ handler: @escaping (AudioBufferEvent) -> Void) -> UUID {
        let id = UUID()
        handlersLock.lock()
        bufferHandlers[id] = handler
        handlersLock.unlock()
        return id
    }

    func removeBufferHandler(id: UUID) {
        handlersLock.lock()
        bufferHandlers[id] = nil
        handlersLock.unlock()
    }

    func removeAllBufferHandlers() {
        handlersLock.lock()
        bufferHandlers.removeAll()
        handlersLock.unlock()
    }

    // MARK: - Lifecycle

    /// Full start: opens a new audio file and begins recording.
    func start() throws {
        guard !engine.isRunning else { return }

        let inputNode = engine.inputNode

        // Enable Apple's voice processing pipeline — activates the same noise-suppression
        // and voice-isolation stack used by FaceTime and Teams. Filters out keyboard clicks,
        // background noise, and other non-speech sounds from the mic capture.
        // Must be set BEFORE installTap / engine.prepare() on a fresh engine instance.
        if !inputNode.isVoiceProcessingEnabled {
            try? inputNode.setVoiceProcessingEnabled(true)
        }

        let format = inputNode.outputFormat(forBus: 0)

        frameCountLock.lock()
        capturedFrameCount = 0
        frameCountLock.unlock()
        
        finishedFileURL = nil

        // Open the audio file for writing — one file per full session
        let fileURL = Self.makeRecordingURL()
        audioFile = try? AVAudioFile(forWriting: fileURL, settings: format.settings)

        installTap(format: format)

        engine.prepare()
        try engine.start()
    }

    /// Pause: stops the tap and the engine but keeps the audio file open.
    /// Resuming will continue writing to the same file seamlessly.
    func pauseCapture() {
        engine.inputNode.removeTap(onBus: 0)
        if engine.isRunning { engine.stop() }
        // audioFile intentionally NOT closed — resume will continue writing to it
    }

    /// Resume: reinstalls the tap and restarts the engine.
    /// Writes continue into the same audio file opened by start().
    func resumeCapture() throws {
        guard !engine.isRunning else { return }
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        installTap(format: format)
        engine.prepare()
        try engine.start()
    }

    /// Full stop: closes and finalizes the audio file, clears all handlers.
    func stop() {
        if engine.isRunning {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        removeAllBufferHandlers()
        
        frameCountLock.lock()
        capturedFrameCount = 0
        frameCountLock.unlock()

        // Always finalize the audio file, even if the engine was already stopped (e.g. after pauseCapture)
        finishedFileURL = audioFile?.url
        audioFile = nil
    }

    // MARK: - Private

    private func installTap(format: AVAudioFormat) {
        engine.inputNode.removeTap(onBus: 0)
        engine.inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            
            self.frameCountLock.lock()
            let startFrame = self.capturedFrameCount
            self.capturedFrameCount += AVAudioFramePosition(buffer.frameLength)
            self.frameCountLock.unlock()

            // Write to the single open audio file (audio thread — one writer, safe)
            do {
                try self.audioFile?.write(from: buffer)
            } catch {
                DispatchQueue.main.async {
                    self.onError?(.diskSpaceFull)
                }
            }

            let event = AudioBufferEvent(
                buffer: buffer,
                startTime: Double(startFrame) / format.sampleRate,
                duration: Double(buffer.frameLength) / format.sampleRate,
                sampleRate: format.sampleRate
            )

            self.currentHandlers().forEach { $0(event) }
        }
    }

    private func currentHandlers() -> [(AudioBufferEvent) -> Void] {
        handlersLock.lock()
        let handlers = Array(bufferHandlers.values)
        handlersLock.unlock()
        return handlers
    }

    private static func makeRecordingURL() -> URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let filename = "recording_\(Int(Date().timeIntervalSince1970)).caf"
        return documents.appendingPathComponent(filename)
    }
}

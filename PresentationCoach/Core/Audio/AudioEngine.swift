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

    var errorDescription: String? {
        switch self {
        case .microphoneDenied:
            return "Microphone permission is required for live coaching."
        }
    }
}

final class AudioEngine {
    private let engine = AVAudioEngine()
    private let bufferSize: AVAudioFrameCount = 4096

    private var bufferHandlers: [UUID: (AudioBufferEvent) -> Void] = [:]
    private let handlersLock = NSLock()
    private var capturedFrameCount: AVAudioFramePosition = 0

    // MARK: - Audio file recording
    private var audioFile: AVAudioFile?
    /// Set after stop() — the URL of the finished recording, or nil if writing failed.
    private(set) var finishedFileURL: URL?

    static func requestMicrophoneAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }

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

    func start() throws {
        guard !engine.isRunning else { return }

        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        capturedFrameCount = 0
        finishedFileURL = nil

        // Open the audio file for writing (best-effort; recording still works if this fails)
        let fileURL = Self.makeRecordingURL()
        audioFile = try? AVAudioFile(forWriting: fileURL, settings: format.settings)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            let startFrame = self.capturedFrameCount
            self.capturedFrameCount += AVAudioFramePosition(buffer.frameLength)

            // Write to file (audio thread — only one writer, safe)
            try? self.audioFile?.write(from: buffer)

            let event = AudioBufferEvent(
                buffer: buffer,
                startTime: Double(startFrame) / format.sampleRate,
                duration: Double(buffer.frameLength) / format.sampleRate,
                sampleRate: format.sampleRate
            )

            self.currentHandlers().forEach { $0(event) }
        }

        engine.prepare()
        try engine.start()
    }

    func stop() {
        guard engine.isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)  // No more tap callbacks after this
        engine.stop()
        removeAllBufferHandlers()
        capturedFrameCount = 0

        // Capture the URL before releasing the file
        finishedFileURL = audioFile?.url
        audioFile = nil
    }

    // MARK: - Private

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

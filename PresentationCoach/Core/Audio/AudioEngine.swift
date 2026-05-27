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
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            let startFrame = self.capturedFrameCount
            self.capturedFrameCount += AVAudioFramePosition(buffer.frameLength)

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
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        removeAllBufferHandlers()
        capturedFrameCount = 0
    }

    private func currentHandlers() -> [(AudioBufferEvent) -> Void] {
        handlersLock.lock()
        let handlers = Array(bufferHandlers.values)
        handlersLock.unlock()
        return handlers
    }
}

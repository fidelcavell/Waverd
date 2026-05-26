import AVFoundation
import Foundation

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

    private var speechBufferHandler: ((AVAudioPCMBuffer) -> Void)?

    static func requestMicrophoneAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func setSpeechBufferHandler(_ handler: ((AVAudioPCMBuffer) -> Void)?) {
        speechBufferHandler = handler
    }

    func start() throws {
        guard !engine.isRunning else { return }

#if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.allowBluetoothHFP, .defaultToSpeaker])
        try session.setActive(true)
#endif

        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            self.speechBufferHandler?(buffer)
        }

        engine.prepare()
        try engine.start()
    }

    func stop() {
        guard engine.isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        setSpeechBufferHandler(nil)
#if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
#endif
    }
}

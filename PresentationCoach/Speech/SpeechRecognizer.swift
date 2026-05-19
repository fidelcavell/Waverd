import AVFoundation
internal import Combine
import Foundation
import Speech

enum SpeechError: LocalizedError {
    case notAuthorized
    case recognizerUnavailable

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Speech recognition permission is required for transcription and filler word detection."
        case .recognizerUnavailable:
            return "Speech recognition is not available for the current locale."
        }
    }
}

final class SpeechRecognizer: ObservableObject {
    @Published private(set) var transcript = ""
    @Published private(set) var wordSegments: [WordSegment] = []
    @Published private(set) var latestError: String?

    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func start(locale: Locale = Locale(identifier: "id-ID")) async throws {
        guard await requestAuthorization() else {
            throw SpeechError.notAuthorized
        }

        recognizer = SFSpeechRecognizer(locale: locale)
        guard recognizer?.isAvailable == true else {
            throw SpeechError.recognizerUnavailable
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        if recognizer?.supportsOnDeviceRecognition == true {
            request.requiresOnDeviceRecognition = false
        }

        self.request = request
        task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }

            if let result {
                let transcript = result.bestTranscription.formattedString
                let segments = result.bestTranscription.segments.map { segment in
                    WordSegment(
                        word: segment.substring,
                        start: segment.timestamp,
                        end: segment.timestamp + segment.duration,
                        confidence: segment.confidence
                    )
                }

                DispatchQueue.main.async {
                    self.transcript = transcript
                    self.wordSegments = segments
                }
            }

            if let error {
                DispatchQueue.main.async {
                    self.latestError = error.localizedDescription
                }
            }
        }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        request?.append(buffer)
    }

    func stop() {
        task?.finish()
        request?.endAudio()
        task = nil
        request = nil
    }

    func reset() {
        transcript = ""
        wordSegments = []
        latestError = nil
    }

    private func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
}

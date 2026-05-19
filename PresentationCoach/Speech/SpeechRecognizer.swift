import AVFoundation
import Combine
import Foundation
import WhisperKit

enum SpeechError: LocalizedError {
    case notAuthorized
    case modelUnavailable
    case modelLoadFailed(String)

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Microphone permission is required for transcription and filler word detection."
        case .modelUnavailable:
            return "WhisperKit model is not available on this device."
        case .modelLoadFailed(let reason):
            return "Failed to load speech model: \(reason)"
        }
    }
}

final class SpeechRecognizer: ObservableObject {
    @Published private(set) var transcript = ""
    @Published private(set) var wordSegments: [WordSegment] = []
    @Published private(set) var isModelReady = false
    @Published private(set) var latestError: String?

    private var whisper: WhisperKit?
    private(set) var isRunning = false

    private var audioBuffer: [Float] = []
    private var sampleRate: Double = 16000
    private let chunkDuration: Double = 5
    private var samplesPerChunk: Int { Int(sampleRate * chunkDuration) }
    private var transcribeTask: Task<Void, Never>?

    // Change the parameter type to ModelVariant
    func loadModel(named modelVariant: ModelVariant = .largev3) async throws {
        guard !isModelReady else { return }
        do {
            // ModelVariant has a built-in description property that outputs the correct string
            whisper = try await WhisperKit(model: modelVariant.description)
            await MainActor.run { self.isModelReady = true }
        } catch {
            await MainActor.run { self.latestError = error.localizedDescription }
            throw SpeechError.modelLoadFailed(error.localizedDescription)
        }
    }

    // MARK: - Start / Stop

    func start() async throws {
        guard !isRunning else { return }

        // Load model if not ready yet
        if !isModelReady {
            try await loadModel()
        }

        guard whisper != nil else {
            throw SpeechError.modelUnavailable
        }

        audioBuffer.removeAll()
        isRunning = true  // set BEFORE returning so ViewModel can trust it
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        guard isRunning else { return }

        guard let channelData = buffer.floatChannelData?[0] else { return }
        let frames = Int(buffer.frameLength)
        audioBuffer.append(contentsOf: UnsafeBufferPointer(start: channelData, count: frames))
        sampleRate = buffer.format.sampleRate

        if audioBuffer.count >= samplesPerChunk {
            let chunk = audioBuffer
            audioBuffer.removeAll()
            scheduleTranscription(of: chunk)
        }
    }

    func stop() {
        isRunning = false
        if !audioBuffer.isEmpty {
            let remaining = audioBuffer
            audioBuffer.removeAll()
            scheduleTranscription(of: remaining)
        }
    }

    func reset() {
        transcribeTask?.cancel()
        transcribeTask = nil
        audioBuffer.removeAll()
        isRunning = false
        DispatchQueue.main.async {
            self.transcript = ""
            self.wordSegments = []
            self.latestError = nil
        }
    }

    // MARK: - Transcription

    private func scheduleTranscription(of samples: [Float]) {
        guard let whisper else { return }

        transcribeTask = Task {
            do {
                let options = DecodingOptions(
                    verbose: false, language: "id",
                    wordTimestamps: true
                )

                let results = try await whisper.transcribe(
                    audioArray: samples,
                    decodeOptions: options
                )

                guard let result = results.first else { return }
                let newText = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !newText.isEmpty else { return }

                let segments: [WordSegment] = result.segments.flatMap { segment in
                    (segment.words ?? []).map { word in
                        WordSegment(
                            word: word.word.trimmingCharacters(in: .whitespaces),
                            start: Double(word.start),
                            end: Double(word.end),
                            confidence: Float(Double(word.probability))
                        )
                    }
                }

                await MainActor.run {
                    self.transcript = self.transcript.isEmpty ? newText : self.transcript + " " + newText
                    self.wordSegments.append(contentsOf: segments)
                }
            } catch {
                await MainActor.run {
                    self.latestError = error.localizedDescription
                }
            }
        }
    }
}

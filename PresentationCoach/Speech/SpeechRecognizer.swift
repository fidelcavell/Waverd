import AVFoundation
import Combine
import Foundation
import Speech
import WhisperKit

enum SpeechError: LocalizedError {
    case notAuthorized
    case modelUnavailable
    case modelLoadFailed(String)
    case speechRecognizerUnavailable
    case audioFileUnavailable

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Speech recognition permission is required for live transcription."
        case .modelUnavailable:
            return "WhisperKit model is not available on this device."
        case .modelLoadFailed(let reason):
            return "Failed to load speech model: \(reason)"
        case .speechRecognizerUnavailable:
            return "Speech recognition is not available for the selected language."
        case .audioFileUnavailable:
            return "No recording was captured for final transcription."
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

    private let liveRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "id-ID"))
    private var liveRequest: SFSpeechAudioBufferRecognitionRequest?
    private var liveTask: SFSpeechRecognitionTask?

    private let sampleRate = Double(WhisperKit.sampleRate)
    private lazy var finalAudioFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
    private var finalAudioFile: AVAudioFile?
    private var finalAudioURL: URL?

    private let hallucinations: Set<String> = [
        "[blank_audio]", "(buzzing)", "(typing)", "(music)", "(silence)",
    ]

    private func isHallucination(_ text: String) -> Bool {
        let lowercased = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        // Exact match against known hallucinations
        if hallucinations.contains(lowercased) { return true }
        // Anything wrapped in brackets or parens with no real words
        if lowercased.hasPrefix("[") || lowercased.hasPrefix("(") { return true }
        // Too short to be real speech (single char, punctuation only)
        let words = lowercased.split(separator: " ")
        if words.count == 1 && lowercased.count <= 2 { return true }
        return false
    }

    static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    func loadModel() async throws {
        guard !isModelReady else { return }
        do {
            whisper = try await WhisperKit(WhisperKitConfig(model: ModelVariant.medium.description))
            await MainActor.run { self.isModelReady = true }
        } catch {
            await MainActor.run { self.latestError = error.localizedDescription }
            throw SpeechError.modelLoadFailed(error.localizedDescription)
        }
    }

    // MARK: - Start / Stop

    func start() async throws {
        guard !isRunning else { return }
        guard await Self.requestSpeechAuthorization() else {
            throw SpeechError.notAuthorized
        }
        guard liveRecognizer != nil else {
            throw SpeechError.speechRecognizerUnavailable
        }

        try prepareFinalAudioFile()
        startLiveRecognition()
        isRunning = true
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        guard isRunning else { return }
        liveRequest?.append(buffer)

        guard let normalizedBuffer = normalizedBuffer(from: buffer) else { return }

        do {
            try finalAudioFile?.write(from: normalizedBuffer)
        } catch {
            Task { @MainActor in
                self.latestError = error.localizedDescription
            }
        }
    }

    func stop() async {
        isRunning = false
        liveRequest?.endAudio()
        liveTask?.finish()
        liveRequest = nil
        liveTask = nil
        finalAudioFile = nil

        guard let finalAudioURL else { return }
        await transcribeFinalAudio(at: finalAudioURL)
    }

    func reset() {
        liveTask?.cancel()
        liveTask = nil
        liveRequest = nil
        finalAudioFile = nil
        if let finalAudioURL {
            try? FileManager.default.removeItem(at: finalAudioURL)
        }
        finalAudioURL = nil
        isRunning = false
        DispatchQueue.main.async {
            self.transcript = ""
            self.wordSegments = []
            self.latestError = nil
        }
    }

    // MARK: - Transcription

    private func prepareFinalAudioFile() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PresentationCoach-\(UUID().uuidString)")
            .appendingPathExtension("wav")

        finalAudioURL = url
        finalAudioFile = try AVAudioFile(
            forWriting: url,
            settings: finalAudioFormat.settings,
            commonFormat: finalAudioFormat.commonFormat,
            interleaved: finalAudioFormat.isInterleaved
        )
    }

    private func startLiveRecognition() {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        liveRequest = request

        liveTask = liveRecognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }

            if let result, self.isRunning {
                let liveText = result.bestTranscription.formattedString
                Task { @MainActor in
                    self.transcript = liveText
                }
            }

            if let error, self.isRunning {
                Task { @MainActor in
                    self.latestError = error.localizedDescription
                }
            }
        }
    }

    private func normalizedBuffer(from buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        var normalizedBuffer = buffer

        if buffer.format.channelCount > 1,
           let monoBuffer = AudioProcessor.convertToMono(buffer, mode: .sumChannels(nil)) {
            normalizedBuffer = monoBuffer
        }

        if !normalizedBuffer.format.sampleRate.isEqual(to: sampleRate) || normalizedBuffer.format.channelCount != 1 {
            guard let resampledBuffer = AudioProcessor.resampleAudio(
                fromBuffer: normalizedBuffer,
                toSampleRate: sampleRate,
                channelCount: 1
            ) else {
                return nil
            }
            normalizedBuffer = resampledBuffer
        }

        return normalizedBuffer
    }

    private func transcribeFinalAudio(at url: URL) async {
        defer {
            try? FileManager.default.removeItem(at: url)
            finalAudioURL = nil
        }

        do {
            if whisper == nil {
                try await loadModel()
            }

            guard let whisper else {
                throw SpeechError.modelUnavailable
            }

            let options = DecodingOptions(
                verbose: false,
                language: "id",
                wordTimestamps: true,
                suppressBlank: true
            )

            let results = try await whisper.transcribe(
                audioPath: url.path,
                decodeOptions: options
            )

            guard let result = results.first else {
                throw SpeechError.audioFileUnavailable
            }

            let finalText = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !finalText.isEmpty, !isHallucination(finalText) {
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
                    self.transcript = finalText
                    self.wordSegments = segments
                }
            }
        } catch {
            await MainActor.run {
                self.latestError = error.localizedDescription
            }
        }

        await whisper?.unloadModels()
        whisper = nil
        await MainActor.run {
            self.isModelReady = false
        }
    }
}

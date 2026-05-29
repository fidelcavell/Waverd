import AVFoundation
import Foundation
import Combine
import WhisperKit

enum SpeechError: LocalizedError {
    case modelUnavailable
    case modelLoadFailed(String)
    case audioFileUnavailable
    
    var errorDescription: String? {
        switch self {
        case .modelUnavailable:
            return "WhisperKit model is not available on this device."
        case .modelLoadFailed(let reason):
            return "Failed to load speech model: \(reason)"
        case .audioFileUnavailable:
            return "No recording was captured for final transcription."
        }
    }
}

final class WhisperRecognizer: ObservableObject {
    @Published private(set) var transcript = ""
    @Published private(set) var transcriptSegments: [TranscriptSegment] = []
    @Published private(set) var wordSegments: [WordSegment] = []
    @Published private(set) var isModelReady = false
    @Published private(set) var latestError: String?
    
    private var whisper: WhisperKit?
    private(set) var isRunning = false
    
    private let sampleRate = Double(WhisperKit.sampleRate)
    private lazy var finalAudioFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
    private var finalAudioFile: AVAudioFile?
    private var finalAudioURL: URL?
    
    //    private let hallucinations: Set<String> = [
    //        "[blank_audio]", "(buzzing)", "(typing)", "(music)", "(silence)",
    //    ]
    //
    //    private func isHallucination(_ text: String) -> Bool {
    //        let lowercased = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    //        if hallucinations.contains(lowercased) { return true }
    //        if lowercased.hasPrefix("[") || lowercased.hasPrefix("(") { return true }
    //        let words = lowercased.split(separator: " ")
    //        if words.count == 1 && lowercased.count <= 2 { return true }
    //        return false
    //    }
    
    // MARK: - Model Loading
    
    func loadModel() async throws {
        guard !isModelReady else { return }
        
        do {
            guard let resourceURL = Bundle.main.resourceURL else {
                throw SpeechError.modelLoadFailed("Bundle resource path unavailable.")
            }
            
            let fileManager = FileManager.default
            let nestedCrisperModelURL = resourceURL.appendingPathComponent("CrisperWhisper", isDirectory: true)
            let nestedTokenizerURL = nestedCrisperModelURL.appendingPathComponent("Tokenizer_Crisper", isDirectory: true)
            
            let modelFolderURL: URL
            if fileManager.fileExists(atPath: nestedCrisperModelURL.path) {
                modelFolderURL = nestedCrisperModelURL
            } else {
                // Xcode can flatten copied resources into the bundle root.
                modelFolderURL = resourceURL
            }
            
            let tokenizerURL: URL
            if fileManager.fileExists(atPath: nestedTokenizerURL.path) {
                tokenizerURL = nestedTokenizerURL
            } else {
                tokenizerURL = resourceURL
            }
            
            let config = WhisperKitConfig(
                modelFolder: modelFolderURL.path,
                tokenizerFolder: tokenizerURL,
                download: false
            )
            whisper = try await WhisperKit(config)
            await MainActor.run { self.isModelReady = true }
        } catch {
            await MainActor.run { self.latestError = error.localizedDescription }
            throw SpeechError.modelLoadFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Start / Stop
    
    func start() throws {
        guard !isRunning else { return }
        try prepareFinalAudioFile()
        isRunning = true
    }
    
    func append(_ buffer: AVAudioPCMBuffer) {
        guard isRunning else { return }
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
        finalAudioFile = nil
        
        guard let finalAudioURL else { return }
        await transcribeFinalAudio(at: finalAudioURL)
    }
    
    func reset() {
        finalAudioFile = nil
        if let finalAudioURL {
            try? FileManager.default.removeItem(at: finalAudioURL)
        }
        finalAudioURL = nil
        isRunning = false
        DispatchQueue.main.async {
            self.transcript = ""
            self.transcriptSegments = []
            self.wordSegments = []
            self.latestError = nil
        }
    }
    
    // MARK: - Private
    
    private func prepareFinalAudioFile() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpeechCoach-\(UUID().uuidString)")
            .appendingPathExtension("wav")
        
        finalAudioURL = url
        finalAudioFile = try AVAudioFile(
            forWriting: url,
            settings: finalAudioFormat.settings,
            commonFormat: finalAudioFormat.commonFormat,
            interleaved: finalAudioFormat.isInterleaved
        )
    }
    
    private func normalizedBuffer(from buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        var result = buffer
        
        if buffer.format.channelCount > 1,
           let mono = AudioProcessor.convertToMono(buffer, mode: .sumChannels(nil)) {
            result = mono
        }
        
        if !result.format.sampleRate.isEqual(to: sampleRate) || result.format.channelCount != 1 {
            guard let resampled = AudioProcessor.resampleAudio(
                fromBuffer: result,
                toSampleRate: sampleRate,
                channelCount: 1
            ) else { return nil }
            result = resampled
        }
        
        return result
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
            //            guard !finalText.isEmpty, !isHallucination(finalText) else { return }
            guard !finalText.isEmpty else { return }
            
            let transcriptSegments = result.segments.map { segment in
                TranscriptSegment(
                    start: Double(segment.start),
                    end: Double(segment.end),
                    text: segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            .filter { !$0.text.isEmpty }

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
                self.transcriptSegments = transcriptSegments
                self.wordSegments = segments
            }
        } catch {
            await MainActor.run {
                self.latestError = error.localizedDescription
            }
        }
        
        await whisper?.unloadModels()
        whisper = nil
        await MainActor.run { self.isModelReady = false }
    }
}

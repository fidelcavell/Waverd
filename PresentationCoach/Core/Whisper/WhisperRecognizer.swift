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
    
    static let shared = WhisperRecognizer()
    private var modelLoadTask: Task<Void, Error>?
    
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
        
        if let existingTask = modelLoadTask {
            _ = try await existingTask.value
            return
        }
        
        let task = Task<Void, Error> {
            let modelFolder = Bundle.main.resourceURL ?? Bundle.main.bundleURL
            
            do {
                let config = WhisperKitConfig(modelFolder: modelFolder.path)
                let loadedWhisper = try await WhisperKit(config)
                await MainActor.run {
                    self.whisper = loadedWhisper
                    self.isModelReady = true
                }
            } catch {
                await MainActor.run { self.latestError = error.localizedDescription }
                throw SpeechError.modelLoadFailed(error.localizedDescription)
            }
        }
        
        modelLoadTask = task
        
        do {
            _ = try await task.value
        } catch {
            modelLoadTask = nil
            throw error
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
    
    @Published var transcriptionProgress: Float = 0.0
    
    private func transcribeFinalAudio(at url: URL) async {
        defer {
            try? FileManager.default.removeItem(at: url)
            finalAudioURL = nil
            DispatchQueue.main.async {
                self.transcriptionProgress = 0.0
            }
        }
        
        do {
            print("DEBUG WhisperRecognizer: Starting transcription for audio at \(url.path)")
            if whisper == nil {
                print("DEBUG WhisperRecognizer: Model not loaded, loading now...")
                try await loadModel()
            }
            
            guard let whisper else {
                throw SpeechError.modelUnavailable
            }
            
            let file = try AVAudioFile(forReading: url)
            let totalDuration = Double(file.length) / file.fileFormat.sampleRate
            let estimatedTotalWindows = max(1, Int(ceil(totalDuration / 30.0)))
            
            let options = DecodingOptions(
                verbose: false,
                language: "id",
                wordTimestamps: true,
                suppressBlank: true
            )
            
            let results = try await whisper.transcribe(
                audioPath: url.path,
                decodeOptions: options,
                callback: { progress in
                    let windowId = progress.windowId
                    let currentProgress = min(1.0, Float(windowId) / Float(estimatedTotalWindows))
                    Task { @MainActor in
                        self.transcriptionProgress = currentProgress
                    }
                    return true
                }
            )
            
            Task { @MainActor in
                self.transcriptionProgress = 1.0
            }
            
            print("DEBUG WhisperRecognizer: Transcription finished. Found \(results.count) results.")
            
            guard let result = results.first else {
                print("DEBUG WhisperRecognizer: No results returned from WhisperKit.")
                throw SpeechError.audioFileUnavailable
            }
            
            let finalText = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            print("DEBUG WhisperRecognizer: Final Text: [\(finalText)]")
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
                (segment.words ?? []).compactMap { word in
                    let trimmed = word.word.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return nil }
                    return WordSegment(
                        word: trimmed,
                        start: Double(word.start),
                        end: Double(word.end),
                        confidence: Float(Double(word.probability))
                    )
                }
            }
            
            print("DEBUG WhisperRecognizer: Parsed \(transcriptSegments.count) text segments and \(segments.count) word segments.")
            for (i, seg) in segments.enumerated() {
                print("DEBUG WhisperRecognizer: Word[\(i)]: '\(seg.word)' [\(String(format: "%.2f", seg.start))-\(String(format: "%.2f", seg.end))]s conf=\(String(format: "%.2f", seg.confidence))")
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
    }
}

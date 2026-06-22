import AVFoundation
import CoreML
import Foundation

// MARK: - Second-Pass Result

/// The result of the second-pass gap analysis.
/// Passed to TranscriptAnnotationMerger to replace the heuristic gap-based
/// filler detector with evidence-backed decisions.
struct SecondPassResult {
    /// Gaps that Silero confirmed contain a non-silence, non-speech sound
    /// (i.e. a hesitation filler like "um" or "eh").
    let confirmedFillers: [FillerEvent]

    /// All gap ranges that the confirmer actually analysed.
    /// Used by the merger to suppress the timing-only heuristic for analysed
    /// gaps that were REJECTED, preventing false positives.
    let analyzedRanges: [(start: TimeInterval, end: TimeInterval)]

    static let empty = SecondPassResult(confirmedFillers: [], analyzedRanges: [])
}

// MARK: - Confirmer

/// Performs a second-pass Voice Activity Detection scan on the recorded audio
/// file for every suspicious gap between Whisper word timestamps.
///
/// **Why it helps:**
/// The merger's heuristic gap-based detector fires whenever a gap > 0.4 s is
/// not fully covered by a Silero silence event. That is a timing signal only —
/// it cannot distinguish a genuine filler sound from a natural breath pause or
/// background noise. This class inspects the *actual audio* in the gap and
/// returns a VAD score. Only the "hesitation zone" (0.15 < avg score < 0.75)
/// triggers a confirmed filler injection; clear silence (< 0.15) and clear
/// speech (> 0.75) are both rejected.
final class GapFillerConfirmer {

    // ── Thresholds ──────────────────────────────────────────────────────────
    /// Minimum gap duration to bother analysing. Below this, timing variance
    /// in Whisper timestamps makes any analysis unreliable.
    private let minGapDuration: TimeInterval = 0.35

    /// Silero VAD score range that indicates a "hesitation" sound.
    ///   < hesitationMin  → silence or near-silence   → not a filler
    ///   > hesitationMax  → clear lexical speech       → not a filler
    ///   in between       → non-lexical vocalization   → filler
    private let hesitationScoreMin: Float = 0.15
    private let hesitationScoreMax: Float = 0.75

    // ── Silero parameters (must match SileroAudioFillerDetector) ────────────
    private let targetSampleRate: Double = 16_000
    private let chunkSize = 576 // 36 ms at 16 kHz

    // MARK: - Public API

    /// Analyses the audio file for filler sounds in every gap between
    /// consecutive Whisper word segments.
    ///
    /// - Parameters:
    ///   - audioURL: The full recording file produced by `AudioEngine` (CAF,
    ///     native hardware sample rate).
    ///   - wordSegments: Whisper word-level timestamps for the whole session.
    ///   - existingFillerEvents: Events from the live Silero pass. Gaps that
    ///     are already more than 50 % covered by an existing event are skipped.
    /// - Returns: A `SecondPassResult` with confirmed fillers and the set of
    ///   gap ranges that were actually analysed (including rejected ones).
    func run(
        audioURL: URL,
        wordSegments: [WordSegment],
        existingFillerEvents: [FillerEvent]
    ) async -> SecondPassResult {
        guard wordSegments.count >= 2 else { return .empty }
        guard let model = SileroAudioFillerDetector.sharedModel else {
            print("DEBUG GapFillerConfirmer: Silero model not available — skipping second pass.")
            return .empty
        }
        guard let audioFile = try? AVAudioFile(forReading: audioURL) else {
            print("DEBUG GapFillerConfirmer: Cannot open audio file \(audioURL.lastPathComponent)")
            return .empty
        }

        let fileSampleRate = audioFile.fileFormat.sampleRate
        let fileLength     = audioFile.length

        var confirmedFillers: [FillerEvent] = []
        var analyzedRanges:   [(start: TimeInterval, end: TimeInterval)] = []

        for i in 1 ..< wordSegments.count {
            let prev     = wordSegments[i - 1]
            let curr     = wordSegments[i]
            let gapStart = prev.end
            let gapEnd   = curr.start
            let gap      = gapEnd - gapStart

            guard gap >= minGapDuration else { continue }

            // Skip gaps already well-covered by live Silero events
            let coveredFraction = existingFillerEvents
                .map { max(0, min($0.end, gapEnd) - max($0.start, gapStart)) }
                .reduce(0, +) / gap
            if coveredFraction > 0.5 {
                print("DEBUG GapFillerConfirmer: [\(fmt(gapStart))–\(fmt(gapEnd))]s already \(Int(coveredFraction * 100))% covered by live VAD — skip.")
                continue
            }

            // Extract and resample audio for this gap
            let samples = extractSamples(
                from: audioFile,
                fileLength: fileLength,
                fileSampleRate: fileSampleRate,
                gapStart: gapStart,
                gapEnd: gapEnd
            )
            guard samples.count >= chunkSize else { continue }

            // Record that we analysed this range
            analyzedRanges.append((start: gapStart, end: gapEnd))

            // Run Silero VAD and get the average speech probability
            let avgScore = runVAD(on: samples, model: model)

            print("DEBUG GapFillerConfirmer: [\(fmt(gapStart))–\(fmt(gapEnd))]s gap=\(fmt(gap))s avgVAD=\(String(format: "%.3f", avgScore))", terminator: " ")

            if avgScore >= hesitationScoreMin && avgScore <= hesitationScoreMax {
                // Confidence peaks when score is near the midpoint of the hesitation zone
                let midpoint = (hesitationScoreMin + hesitationScoreMax) / 2
                let halfWidth = (hesitationScoreMax - hesitationScoreMin) / 2
                let normalized = 1.0 - abs(avgScore - midpoint) / halfWidth
                let confidence = Float(0.55 + Double(normalized) * 0.35)
                let type: FillerType = gap >= 1.0 ? .pause : .shortSilence

                confirmedFillers.append(FillerEvent(
                    start: gapStart,
                    end: gapEnd,
                    type: type,
                    confidence: min(0.92, max(0.55, confidence))
                ))
                print("→ ✅ CONFIRMED filler (conf=\(String(format: "%.2f", confidence)))")
            } else {
                print("→ ❌ rejected (score outside hesitation zone [\(hesitationScoreMin)–\(hesitationScoreMax)])")
            }
        }

        print("DEBUG GapFillerConfirmer: Done — \(confirmedFillers.count) confirmed / \(analyzedRanges.count) analysed / \(wordSegments.count - 1) total gaps.")
        return SecondPassResult(confirmedFillers: confirmedFillers, analyzedRanges: analyzedRanges)
    }

    // MARK: - Audio Extraction

    private func extractSamples(
        from audioFile: AVAudioFile,
        fileLength: AVAudioFramePosition,
        fileSampleRate: Double,
        gapStart: TimeInterval,
        gapEnd: TimeInterval
    ) -> [Float] {
        let startFrame  = AVAudioFramePosition(gapStart * fileSampleRate)
        let endFrame    = AVAudioFramePosition(gapEnd   * fileSampleRate)
        let frameCount  = AVAudioFrameCount(max(0, endFrame - startFrame))
        guard frameCount > 0, startFrame >= 0, startFrame < fileLength else { return [] }

        let safeCount = AVAudioFrameCount(min(Int64(frameCount), fileLength - startFrame))
        guard safeCount > 0 else { return [] }

        audioFile.framePosition = startFrame

        let fmt = audioFile.processingFormat
        guard let buffer = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: safeCount),
              (try? audioFile.read(into: buffer, frameCount: safeCount)) != nil,
              buffer.frameLength > 0,
              let channelData = buffer.floatChannelData else { return [] }

        let readFrames   = Int(buffer.frameLength)
        let channelCount = Int(buffer.format.channelCount)

        // Mix down to mono
        var mono = [Float](repeating: 0, count: readFrames)
        for ch in 0 ..< channelCount {
            for i in 0 ..< readFrames { mono[i] += channelData[ch][i] }
        }
        if channelCount > 1 {
            let div = Float(channelCount)
            for i in 0 ..< readFrames { mono[i] /= div }
        }

        // Nearest-neighbour resample to 16 kHz
        guard fileSampleRate != targetSampleRate else { return mono }
        let ratio       = fileSampleRate / targetSampleRate
        let targetCount = Int(Double(readFrames) / ratio)
        var resampled   = [Float]()
        resampled.reserveCapacity(targetCount)
        for i in 0 ..< targetCount {
            let idx = min(Int(Double(i) * ratio), readFrames - 1)
            resampled.append(mono[idx])
        }
        return resampled
    }

    // MARK: - Silero Inference

    /// Runs the shared Silero model on pre-resampled 16 kHz mono samples and
    /// returns the **average** speech probability across all 36 ms chunks.
    ///
    /// A fresh LSTM hidden/cell state is used for each gap so that context
    /// from the rest of the recording doesn't bleed into the isolated window.
    private func runVAD(on samples: [Float], model: MLModel) -> Float {
        guard let hidden = try? MLMultiArray(shape: [1, 128], dataType: .float32),
              let cell   = try? MLMultiArray(shape: [1, 128], dataType: .float32) else { return 0.5 }
        for i in 0 ..< 128 { hidden[i] = 0.0; cell[i] = 0.0 }

        var currentHidden = hidden
        var currentCell   = cell
        var scores        = [Float]()
        var offset        = 0

        while offset + chunkSize <= samples.count {
            let chunk = Array(samples[offset ..< (offset + chunkSize)])
            offset += chunkSize

            guard let inputArray = try? MLMultiArray(shape: [1, NSNumber(value: chunkSize)], dataType: .float32) else { continue }
            for i in 0 ..< chunkSize { inputArray[i] = NSNumber(value: chunk[i]) }

            guard
                let features  = try? MLDictionaryFeatureProvider(dictionary: [
                    "audio_input":  inputArray,
                    "hidden_state": currentHidden,
                    "cell_state":   currentCell
                ]),
                let output    = try? model.prediction(from: features),
                let vadOut    = output.featureValue(for: "vad_output")?.multiArrayValue,
                let newHidden = output.featureValue(for: "new_hidden_state")?.multiArrayValue,
                let newCell   = output.featureValue(for: "new_cell_state")?.multiArrayValue
            else { continue }

            scores.append(vadOut[0].floatValue)

            // Deep-copy LSTM states to avoid stride/memory aliasing issues
            if let safeH = try? MLMultiArray(shape: [1, 128], dataType: .float32),
               let safeC = try? MLMultiArray(shape: [1, 128], dataType: .float32) {
                for i in 0 ..< 128 { safeH[i] = newHidden[i]; safeC[i] = newCell[i] }
                currentHidden = safeH
                currentCell   = safeC
            }
        }

        return scores.isEmpty ? 0.5 : scores.reduce(0, +) / Float(scores.count)
    }

    // MARK: - Helpers
    private func fmt(_ t: TimeInterval) -> String { String(format: "%.2f", t) }
}

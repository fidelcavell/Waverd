import AVFoundation
import Foundation

protocol AudioFillerDetecting: AnyObject {
    func start()
    func process(_ event: AudioBufferEvent)
    func stop() -> [FillerEvent]
    func reset()
}

final class HeuristicAudioFillerDetector: AudioFillerDetecting {
    fileprivate struct BufferFeatures {
        let start: TimeInterval
        let end: TimeInterval
        let rms: Float
        let zeroCrossingRate: Float
    }

    private struct HesitationCandidate {
        var start: TimeInterval
        var end: TimeInterval
        var rmsValues: [Float]
        var zeroCrossingRates: [Float]

        var duration: TimeInterval {
            max(0, end - start)
        }

        var averageRMS: Float {
            guard !rmsValues.isEmpty else { return 0 }
            return rmsValues.reduce(0, +) / Float(rmsValues.count)
        }

        var averageZeroCrossingRate: Float {
            guard !zeroCrossingRates.isEmpty else { return 0 }
            return zeroCrossingRates.reduce(0, +) / Float(zeroCrossingRates.count)
        }
    }

    private let processingQueue = DispatchQueue(label: "PresentationCoach.AudioFillerDetector", qos: .userInitiated)

    private let silenceThreshold: Float = 0.012
    private let voicedThreshold: Float = 0.025
    private let sustainedVoiceMaximumZCR: Float = 0.18
    private let pauseMinimumDuration: TimeInterval = 0.75
    private let hesitationMinimumDuration: TimeInterval = 0.38
    private let hesitationMaximumDuration: TimeInterval = 3.0
    private let mergeGap: TimeInterval = 0.22

    private var isRunning = false
    private var events: [FillerEvent] = []
    private var silenceStart: TimeInterval?
    private var silenceEnd: TimeInterval?
    private var hesitationCandidate: HesitationCandidate?

    func start() {
        processingQueue.sync {
            resetLocked()
            isRunning = true
        }
    }

    func process(_ event: AudioBufferEvent) {
        guard let features = BufferFeatures(event: event) else { return }

        processingQueue.async { [weak self] in
            guard let self, self.isRunning else { return }
            self.consume(features)
        }
    }

    func stop() -> [FillerEvent] {
        processingQueue.sync {
            finalizePause(endingAt: nil)
            finalizeHesitation()
            isRunning = false
            return events.sorted { $0.start < $1.start }
        }
    }

    func reset() {
        processingQueue.sync {
            resetLocked()
        }
    }

    private func consume(_ features: BufferFeatures) {
        if features.rms < silenceThreshold {
            if silenceStart == nil {
                silenceStart = features.start
            }
            silenceEnd = features.end
            finalizeHesitation()
            return
        }

        finalizePause(endingAt: features.start)

        let isSustainedVoicing = features.rms >= voicedThreshold
            && features.zeroCrossingRate <= sustainedVoiceMaximumZCR

        guard isSustainedVoicing else {
            finalizeHesitation()
            return
        }

        if var candidate = hesitationCandidate {
            candidate.end = features.end
            candidate.rmsValues.append(features.rms)
            candidate.zeroCrossingRates.append(features.zeroCrossingRate)
            hesitationCandidate = candidate
        } else {
            hesitationCandidate = HesitationCandidate(
                start: features.start,
                end: features.end,
                rmsValues: [features.rms],
                zeroCrossingRates: [features.zeroCrossingRate]
            )
        }
    }

    private func finalizePause(endingAt explicitEnd: TimeInterval?) {
        guard let start = silenceStart else { return }
        let end = explicitEnd ?? silenceEnd ?? start
        silenceStart = nil
        silenceEnd = nil

        guard end - start >= pauseMinimumDuration else { return }
        appendEvent(
            FillerEvent(
                start: start,
                end: end,
                type: .pause,
                confidence: min(0.95, Float(0.65 + (end - start) * 0.12))
            )
        )
    }

    private func finalizeHesitation() {
        guard let candidate = hesitationCandidate else { return }
        hesitationCandidate = nil

        guard candidate.duration >= hesitationMinimumDuration,
              candidate.duration <= hesitationMaximumDuration else { return }

        let zcr = candidate.averageZeroCrossingRate
        let type: FillerType
        if zcr < 0.055 {
            type = .hmm
        } else if candidate.duration >= 0.55 && zcr < 0.11 {
            type = .umm
        } else {
            type = .eee
        }

        let confidence = min(
            0.96,
            0.50 + Float(candidate.duration * 0.18) + max(0, sustainedVoiceMaximumZCR - zcr)
        )

        appendEvent(
            FillerEvent(
                start: candidate.start,
                end: candidate.end,
                type: type,
                confidence: confidence
            )
        )
    }

    private func appendEvent(_ event: FillerEvent) {
        guard let last = events.last,
              last.type == event.type,
              event.start - last.end <= mergeGap else {
            events.append(event)
            return
        }

        events[events.count - 1] = FillerEvent(
            start: last.start,
            end: max(last.end, event.end),
            type: last.type,
            confidence: max(last.confidence, event.confidence)
        )
    }

    private func resetLocked() {
        isRunning = false
        events = []
        silenceStart = nil
        silenceEnd = nil
        hesitationCandidate = nil
    }
}

private extension HeuristicAudioFillerDetector.BufferFeatures {
    init?(event: AudioBufferEvent) {
        guard let samples = event.buffer.monoSamples(),
              !samples.isEmpty else { return nil }

        var sumSquares: Float = 0
        var crossings = 0
        var previous = samples[0]

        for sample in samples {
            sumSquares += sample * sample
            if (previous < 0 && sample >= 0) || (previous >= 0 && sample < 0) {
                crossings += 1
            }
            previous = sample
        }

        let frameCount = Float(samples.count)
        self.init(
            start: event.startTime,
            end: event.endTime,
            rms: sqrt(sumSquares / frameCount),
            zeroCrossingRate: Float(crossings) / frameCount
        )
    }
}

private extension AVAudioPCMBuffer {
    func monoSamples() -> [Float]? {
        guard let channelData = floatChannelData else { return nil }

        let frameCount = Int(frameLength)
        let channelCount = Int(format.channelCount)
        guard frameCount > 0, channelCount > 0 else { return nil }

        var samples = [Float](repeating: 0, count: frameCount)
        for channel in 0..<channelCount {
            let channelSamples = channelData[channel]
            for frame in 0..<frameCount {
                samples[frame] += channelSamples[frame]
            }
        }

        if channelCount > 1 {
            let divisor = Float(channelCount)
            for frame in 0..<frameCount {
                samples[frame] /= divisor
            }
        }

        return samples
    }
}

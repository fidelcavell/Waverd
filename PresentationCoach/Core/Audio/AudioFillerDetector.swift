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
    }

    private let processingQueue = DispatchQueue(label: "PresentationCoach.AudioFillerDetector", qos: .userInitiated)

    private let silenceThreshold: Float = 0.015
    private let pauseMinimumDuration: TimeInterval = 1.5
    private let mergeGap: TimeInterval = 0.22

    private var isRunning = false
    private var events: [FillerEvent] = []
    private var silenceStart: TimeInterval?
    private var silenceEnd: TimeInterval?

    func start() {
        print("DEBUG AudioFillerDetector: start()")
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
        print("DEBUG AudioFillerDetector: stop() called. Finalizing events...")
        return processingQueue.sync {
            finalizePause(endingAt: nil)
            isRunning = false
            let finalEvents = events.sorted { $0.start < $1.start }
            print("DEBUG AudioFillerDetector: Detected \(finalEvents.count) pause events.")
            return finalEvents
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
                print("DEBUG AudioFillerDetector: Silence started at \(String(format: "%.2f", features.start))")
                silenceStart = features.start
            }
            silenceEnd = features.end
            return
        }

        if let _ = silenceStart {
            print("DEBUG AudioFillerDetector: Silence interrupted by sound at \(String(format: "%.2f", features.start)) (RMS: \(features.rms))")
        }
        finalizePause(endingAt: features.start)
    }

    private func finalizePause(endingAt explicitEnd: TimeInterval?) {
        guard let start = silenceStart else { return }
        let end = explicitEnd ?? silenceEnd ?? start
        silenceStart = nil
        silenceEnd = nil

        let duration = end - start
        if duration < 0.35 { 
            print("DEBUG AudioFillerDetector: Silence too short (\(String(format: "%.2f", duration))s). Ignored.")
            return 
        }
        
        let type: FillerType = duration >= pauseMinimumDuration ? .pause : .shortSilence
        let confidence = min(0.95, Float(0.65 + (duration) * 0.12))
        
        if type == .pause {
            print("DEBUG AudioFillerDetector: Valid pause detected. Dur: \(String(format: "%.2f", duration))s, Conf: \(confidence)")
        } else {
            print("DEBUG AudioFillerDetector: Short silence detected. Dur: \(String(format: "%.2f", duration))s")
        }
        
        appendEvent(
            FillerEvent(
                start: start,
                end: end,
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
    }
}

private extension HeuristicAudioFillerDetector.BufferFeatures {
    init?(event: AudioBufferEvent) {
        guard let samples = event.buffer.monoSamples(),
              !samples.isEmpty else { return nil }

        var sumSquares: Float = 0
        for sample in samples {
            sumSquares += sample * sample
        }

        let frameCount = Float(samples.count)
        self.init(
            start: event.startTime,
            end: event.endTime,
            rms: sqrt(sumSquares / frameCount)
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

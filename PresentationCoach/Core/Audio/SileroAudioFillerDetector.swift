import AVFoundation
import CoreML
import Foundation

protocol AudioFillerDetecting: AnyObject {
    func start()
    func process(_ event: AudioBufferEvent)
    func stop() -> [FillerEvent]
    func reset()
}

final class SileroAudioFillerDetector: AudioFillerDetecting {
    private let processingQueue = DispatchQueue(label: "PresentationCoach.SileroAudioFillerDetector", qos: .userInitiated)

    // Silero model and states
    private static var sharedModel: MLModel?
    private var hiddenState: MLMultiArray?
    private var cellState: MLMultiArray?

    // Audio Conversion
    private let targetSampleRate: Double = 16000

    // Audio Buffer
    private let chunkSize = 576 // 36ms at 16kHz
    private var sampleBuffer: [Float] = []
    
    // Heuristic State
    private let pauseMinimumDuration: TimeInterval = 1.0
    private let mergeGap: TimeInterval = 0.25
    private let speechThreshold: Float = 0.5
    
    private var isRunning = false
    private var events: [FillerEvent] = []
    
    private var silenceStart: TimeInterval?
    private var silenceEnd: TimeInterval?
    
    private var currentTime: TimeInterval = 0

    init() {
        if Self.sharedModel == nil {
            Task {
                await Self.preloadModel()
            }
        }
    }

    static func preloadModel() async {
        guard sharedModel == nil else { return }
        
        if let url = Bundle.main.url(forResource: "silero-vad-unified-v6.0.0", withExtension: "mlmodelc") {
            do {
                let config = MLModelConfiguration()
                config.computeUnits = .all
                let loadedModel = try await MLModel.load(contentsOf: url, configuration: config)
                sharedModel = loadedModel
                print("DEBUG SileroVAD: Successfully loaded model")
            } catch {
                print("DEBUG SileroVAD: Error loading model: \(error)")
            }
        } else {
            print("DEBUG SileroVAD: Model not found in bundle!")
        }
    }
    
    private func resetStates() {
        do {
            hiddenState = try MLMultiArray(shape: [1, 128], dataType: .float32)
            cellState = try MLMultiArray(shape: [1, 128], dataType: .float32)
            for i in 0..<128 {
                hiddenState?[i] = 0.0
                cellState?[i] = 0.0
            }
        } catch {
            print("DEBUG SileroVAD: Failed to initialize states")
        }
    }

    func start() {
        print("DEBUG SileroVAD: start()")
        processingQueue.sync {
            resetLocked()
            isRunning = true
            currentTime = 0
        }
    }

    func process(_ event: AudioBufferEvent) {
        let buffer = event.buffer
        processingQueue.async { [weak self] in
            guard let self, self.isRunning else { return }
            self.consume(buffer: buffer, startTime: event.startTime)
        }
    }

    func stop() -> [FillerEvent] {
        print("DEBUG SileroVAD: stop() called. Finalizing events...")
        return processingQueue.sync {
            finalizePause(endingAt: nil)
            isRunning = false
            let finalEvents = events.sorted { $0.start < $1.start }
            print("DEBUG SileroVAD: Detected \(finalEvents.count) pause/silence events.")
            return finalEvents
        }
    }

    func reset() {
        processingQueue.sync {
            resetLocked()
        }
    }

    private func resetLocked() {
        isRunning = false
        events = []
        silenceStart = nil
        silenceEnd = nil
        sampleBuffer.removeAll()
        resetStates()
    }

    private func consume(buffer: AVAudioPCMBuffer, startTime: TimeInterval) {
        guard let samples = buffer.monoSamples() else { return }
        
        let inputRate = buffer.format.sampleRate
        let resampled: [Float]
        if inputRate == targetSampleRate {
            resampled = samples
        } else {
            let ratio = inputRate / targetSampleRate
            let targetCount = Int(Double(samples.count) / ratio)
            var temp: [Float] = []
            temp.reserveCapacity(targetCount)
            for i in 0..<targetCount {
                let index = Int(Double(i) * ratio)
                if index < samples.count {
                    temp.append(samples[index])
                }
            }
            resampled = temp
        }
        
        sampleBuffer.append(contentsOf: resampled)
        
        if currentTime < startTime {
            currentTime = startTime
        }
        
        while sampleBuffer.count >= chunkSize {
            let chunk = Array(sampleBuffer.prefix(chunkSize))
            sampleBuffer.removeFirst(chunkSize)
            
            let chunkDuration = TimeInterval(chunkSize) / targetSampleRate
            let chunkEnd = currentTime + chunkDuration
            currentTime = chunkEnd
            
            runInference(on: chunk, time: chunkEnd)
        }
    }

    private func runInference(on chunk: [Float], time: TimeInterval) {
        guard let model = Self.sharedModel, let hidden = hiddenState, let cell = cellState else { return }
        
        do {
            let inputArray = try MLMultiArray(shape: [1, NSNumber(value: chunkSize)], dataType: .float32)
            for i in 0..<chunkSize {
                inputArray[i] = NSNumber(value: chunk[i])
            }
            
            let featureProvider = try MLDictionaryFeatureProvider(dictionary: [
                "audio_input": inputArray,
                "hidden_state": hidden,
                "cell_state": cell
            ])
            
            let output = try model.prediction(from: featureProvider)
            
            if let vadOutput = output.featureValue(for: "vad_output")?.multiArrayValue,
               let newHidden = output.featureValue(for: "new_hidden_state")?.multiArrayValue,
               let newCell = output.featureValue(for: "new_cell_state")?.multiArrayValue {
                
                // Safely deep copy state using exact indexing to avoid stride/memory issues
                if let safeHidden = try? MLMultiArray(shape: [1, 128], dataType: .float32),
                   let safeCell = try? MLMultiArray(shape: [1, 128], dataType: .float32) {
                    for i in 0..<128 {
                        safeHidden[i] = newHidden[i]
                        safeCell[i] = newCell[i]
                    }
                    self.hiddenState = safeHidden
                    self.cellState = safeCell
                }
                
                let probability = vadOutput[0].floatValue
                // print("DEBUG SileroVAD: prob=\(probability) at \(time)s")
                
                if probability < speechThreshold {
                    // NON-SPEECH (Silence or Noise)
                    if silenceStart == nil {
                        silenceStart = time - (TimeInterval(chunkSize) / targetSampleRate)
                    }
                    silenceEnd = time
                } else {
                    // SPEECH
                    finalizePause(endingAt: time)
                }
            }
        } catch {
            print("DEBUG SileroVAD: Inference error: \(error)")
        }
    }

    private func finalizePause(endingAt explicitEnd: TimeInterval?) {
        guard let start = silenceStart else { return }
        let end = explicitEnd ?? silenceEnd ?? start
        silenceStart = nil
        silenceEnd = nil

        let duration = end - start
        if duration < 0.35 { return }
        
        let type: FillerType = duration >= pauseMinimumDuration ? .pause : .shortSilence
        let confidence = min(0.95, Float(0.65 + (duration) * 0.12))
        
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
              event.start - last.end <= mergeGap else {
            events.append(event)
            return
        }

        let newType: FillerType = (last.type == .pause || event.type == .pause) ? .pause : .shortSilence
        events[events.count - 1] = FillerEvent(
            start: last.start,
            end: max(last.end, event.end),
            type: newType,
            confidence: max(last.confidence, event.confidence)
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

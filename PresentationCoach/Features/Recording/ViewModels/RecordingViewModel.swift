import AVFoundation
import Combine
import Foundation

@MainActor
final class RecordingViewModel: ObservableObject {
    @Published var isRecording = false
    @Published var isPaused = false
    @Published var isStarting = false
    @Published var isLoadingModel = false
    @Published var elapsedTime: TimeInterval = 0
    @Published var transcript = ""
    @Published var wordSegments: [WordSegment] = []
    @Published var fillerEvents: [FillerEvent] = []
    @Published var annotatedTranscript = AnnotatedTranscript()
    @Published var analysis = AnalysisResult()
    @Published var errorMessage: String?
    @Published var waveformSamples: [Float] = []

    private let audioEngine = AudioEngine()
    private let whisperRecognizer = WhisperRecognizer()
    private let textFillerDetector = FillerWordDetector()
    private let transcriptAnnotationMerger = TranscriptAnnotationMerger()
    private let audioFillerDetector: AudioFillerDetecting = HeuristicAudioFillerDetector()

    // Retained after stopRecording so the master session's segments are
    // available without re-analyzing.
    private var lastFillerResult: FillerResult?

    private static let maxWaveformBars = 60

    private var cancellables: Set<AnyCancellable> = []
    private var elapsedTimer: Timer?
    private var startDate: Date?
    /// Elapsed time accumulated before the current segment (used when resuming).
    private var elapsedTimeAtPause: TimeInterval = 0
    /// URL of the in-progress audio file, kept so Retry can delete it.
    private var pendingAudioURL: URL?

    init() {
        whisperRecognizer.$latestError
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                self?.errorMessage = error
            }
            .store(in: &cancellables)
    }

    // MARK: - Model Preloading

    func preloadModel() async {
        guard !whisperRecognizer.isModelReady else { return }
        isLoadingModel = true
        do {
            try await whisperRecognizer.loadModel()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoadingModel = false
    }

    // MARK: - Recording

    func startRecording() async {
        guard !isRecording, !isStarting else { return }
        isStarting = true

        do {
            guard await AudioEngine.requestMicrophoneAccess() else {
                throw AudioEngineError.microphoneDenied
            }

            resetSessionState()
            try whisperRecognizer.start()
            audioFillerDetector.start()

            let recognizer = whisperRecognizer
            let detector = audioFillerDetector
            audioEngine.addBufferHandler { [weak recognizer] event in
                recognizer?.append(event.buffer)
            }
            audioEngine.addBufferHandler { event in
                detector.process(event)
            }
            audioEngine.addBufferHandler { [weak self] event in
                let rms = Self.rms(buffer: event.buffer)
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.waveformSamples.append(rms)
                    if self.waveformSamples.count > Self.maxWaveformBars {
                        self.waveformSamples.removeFirst(
                            self.waveformSamples.count - Self.maxWaveformBars
                        )
                    }
                }
            }

            startDate = Date()
            try audioEngine.start()
            startElapsedTimer()

            isRecording = true
        } catch {
            _ = await stopRuntime()
            errorMessage = error.localizedDescription
        }

        isStarting = false
    }

    // MARK: - Pause / Resume / Discard

    /// Stops the audio engine and timer without processing anything.
    /// Sets `isPaused = true` so the UI can show the 3-button choice.
    func pauseRecording() {
        guard isRecording else { return }
        isRecording = false
        isPaused = true
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        elapsedTimeAtPause = elapsedTime
        pendingAudioURL = audioEngine.finishedFileURL   // nil until engine stops
        audioEngine.stop()                              // flushes file; sets finishedFileURL
        pendingAudioURL = audioEngine.finishedFileURL
        audioFillerDetector.stop()
        // Leave whisperRecognizer running — its accumulated state is needed for Resume or Submit.
    }

    /// Restarts audio capture and the timer, appending to the same Whisper session.
    func resumeRecording() async {
        guard isPaused, !isRecording, !isStarting else { return }
        isPaused = false
        isStarting = true

        do {
            audioFillerDetector.start()

            let recognizer = whisperRecognizer
            let detector = audioFillerDetector
            audioEngine.addBufferHandler { [weak recognizer] event in
                recognizer?.append(event.buffer)
            }
            audioEngine.addBufferHandler { event in
                detector.process(event)
            }
            audioEngine.addBufferHandler { [weak self] event in
                let rms = Self.rms(buffer: event.buffer)
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.waveformSamples.append(rms)
                    if self.waveformSamples.count > Self.maxWaveformBars {
                        self.waveformSamples.removeFirst(
                            self.waveformSamples.count - Self.maxWaveformBars
                        )
                    }
                }
            }

            // Resume the engine (opens a new audio file segment)
            startDate = Date()
            try audioEngine.start()
            resumeElapsedTimer()
            isRecording = true
        } catch {
            isPaused = true
            isRecording = false
            errorMessage = error.localizedDescription
        }

        isStarting = false
    }

    /// Discards the paused session — deletes the audio file and resets all state.
    func discardRecording() {
        guard isPaused else { return }
        isPaused = false
        if let url = pendingAudioURL {
            try? FileManager.default.removeItem(at: url)
        }
        pendingAudioURL = nil
        whisperRecognizer.reset()
        audioFillerDetector.reset()
        resetSessionState()
    }

    func stopRecording() async -> [SpeechSession] {
        // stopRecording() is now called only after pauseRecording() has already
        // stopped the engine. We just need to run the Whisper/NLP pipeline.
        guard isPaused else { return [] }
        isPaused = false
        isStarting = true
        isLoadingModel = true
        defer {
            isStarting = false
            isLoadingModel = false
        }

        // Finish Whisper transcription
        await whisperRecognizer.stop()
        let detectedFillerEvents = audioFillerDetector.stop()
        let recordingURL = pendingAudioURL
        pendingAudioURL = nil

        transcript = whisperRecognizer.transcript
        wordSegments = whisperRecognizer.wordSegments
        fillerEvents = detectedFillerEvents
        annotatedTranscript = AnnotatedTranscript(
            segments: whisperRecognizer.transcriptSegments,
            fillerEvents: detectedFillerEvents
        )
        refreshNLP(with: detectedFillerEvents)

        let finishedTranscript = transcript
        let finishedAnalysis = analysis
        let finishedDuration = elapsedTime
        let finishedStartDate = startDate ?? Date()
        // lastFillerResult is set by refreshNLP() above
        let masterSegments = lastFillerResult.map {
            transcriptAnnotationMerger.merge(
                textResult: $0,
                wordSegments: wordSegments,
                audioEvents: detectedFillerEvents
            )
        } ?? []
        let injectedFillerCount = masterSegments.filter { $0.word == "[filler]" }.count

        let masterSession = SpeechSession(
            date: finishedStartDate,
            title: "Master Recording",
            kind: "master",
            duration: finishedDuration,
            transcript: finishedTranscript,
            fillerCount: finishedAnalysis.fillerCount + injectedFillerCount,
            totalWords: finishedAnalysis.totalWords,
            highlightedSegments: masterSegments,
            fillerEvents: detectedFillerEvents,
            audioFileURL: recordingURL
        )

        guard masterSession.duration > 1 || !masterSession.transcript.isEmpty else { return [] }

        return [masterSession]
    }

    func cancelRecording() async {
        guard isRecording || isStarting || isPaused else { return }
        isRecording = false
        isStarting = false
        isPaused = false
        pendingAudioURL = nil
        _ = await stopRuntime()
    }

    // MARK: - Private

    private func startElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let startDate = self.startDate else { return }
                self.elapsedTime = Date().timeIntervalSince(startDate)
            }
        }
    }

    private func refreshNLP(with audioEvents: [FillerEvent]) {
        let result = textFillerDetector.analyze(transcript, wordSegments: wordSegments, audioEvents: audioEvents)
        lastFillerResult = result
        analysis = AnalysisResult(
            fillerCount: result.fillerCount,
            totalWords: result.totalWords
        )
    }

    private func resetSessionState() {
        elapsedTime = 0
        elapsedTimeAtPause = 0
        transcript = ""
        wordSegments = []
        fillerEvents = []
        annotatedTranscript = AnnotatedTranscript()
        analysis = AnalysisResult()
        lastFillerResult = nil
        waveformSamples = []
        audioFillerDetector.reset()
        whisperRecognizer.reset()
    }

    // MARK: - Audio helpers

    private static func rms(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }
        let channel = channelData[0]
        var sum: Float = 0
        for i in 0 ..< frameLength { sum += channel[i] * channel[i] }
        return (sum / Float(frameLength)).squareRoot()
    }

    private func stopRuntime() async -> [FillerEvent] {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        audioEngine.stop()
        let detectedFillerEvents = audioFillerDetector.stop()
        await whisperRecognizer.stop()
        return detectedFillerEvents
    }

    /// Timer that adds to `elapsedTimeAtPause` so the clock is continuous across pause/resume.
    private func resumeElapsedTimer() {
        elapsedTimer?.invalidate()
        let base = elapsedTimeAtPause
        let resumeDate = Date()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.elapsedTime = base + Date().timeIntervalSince(resumeDate)
            }
        }
    }
}

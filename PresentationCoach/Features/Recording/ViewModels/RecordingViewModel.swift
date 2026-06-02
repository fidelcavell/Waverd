import Combine
import Foundation

@MainActor
final class RecordingViewModel: ObservableObject {
    @Published var isRecording = false
    @Published var isStarting = false
    @Published var isLoadingModel = false
    @Published var elapsedTime: TimeInterval = 0
    @Published var transcript = ""
    @Published var wordSegments: [WordSegment] = []
    @Published var fillerEvents: [FillerEvent] = []
    @Published var annotatedTranscript = AnnotatedTranscript()
    @Published var analysis = AnalysisResult()
    @Published var errorMessage: String?

    private let audioEngine = AudioEngine()
    private let whisperRecognizer = WhisperRecognizer()
    private let textFillerDetector = FillerWordDetector()
    private let transcriptAnnotationMerger = TranscriptAnnotationMerger()
    private let audioFillerDetector: AudioFillerDetecting = HeuristicAudioFillerDetector()

    // Retained after stopRecording so the master session's segments are
    // available without re-analyzing.
    private var lastFillerResult: FillerResult?

    private var cancellables: Set<AnyCancellable> = []
    private var elapsedTimer: Timer?
    private var startDate: Date?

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

    func stopRecording() async -> [SpeechSession] {
        guard isRecording || isStarting else { return [] }
        isRecording = false
        isStarting = true
        isLoadingModel = true
        defer {
            isStarting = false
            isLoadingModel = false
        }

        let detectedFillerEvents = await stopRuntime()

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
            fillerEvents: detectedFillerEvents
        )

        guard masterSession.duration > 1 || !masterSession.transcript.isEmpty else { return [] }

        return [masterSession]
    }

    func cancelRecording() async {
        guard isRecording || isStarting else { return }
        isRecording = false
        isStarting = false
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
        transcript = ""
        wordSegments = []
        fillerEvents = []
        annotatedTranscript = AnnotatedTranscript()
        analysis = AnalysisResult()
        lastFillerResult = nil
        audioFillerDetector.reset()
        whisperRecognizer.reset()
    }

    private func stopRuntime() async -> [FillerEvent] {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        audioEngine.stop()
        let detectedFillerEvents = audioFillerDetector.stop()
        await whisperRecognizer.stop()
        return detectedFillerEvents
    }
}

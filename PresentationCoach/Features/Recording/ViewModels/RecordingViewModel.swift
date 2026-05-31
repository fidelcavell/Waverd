import Combine
import Foundation

struct RecordingLap: Identifiable, Equatable {
    let id = UUID()
    let index: Int
    let startTime: TimeInterval
    let endTime: TimeInterval

    var duration: TimeInterval {
        max(0, endTime - startTime)
    }
}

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
    @Published var laps: [RecordingLap] = []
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
    private var lapStartTime: TimeInterval = 0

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

    var activeTopicIndex: Int {
        laps.count + 1
    }

    var currentLapElapsedTime: TimeInterval {
        guard isRecording else { return 0 }
        return max(0, elapsedTime - lapStartTime)
    }

    func addLap() {
        guard isRecording, elapsedTime > lapStartTime else { return }
        laps.append(
            RecordingLap(
                index: laps.count + 1,
                startTime: lapStartTime,
                endTime: elapsedTime
            )
        )
        lapStartTime = elapsedTime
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

        var sessions = [masterSession]
        let topicLaps = finalizedLaps()
        sessions.append(contentsOf: topicSessions(
            from: topicLaps,
            masterID: masterSession.id,
            startDate: finishedStartDate
        ))

        return sessions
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
        laps = []
        lapStartTime = 0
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

    private func finalizedLaps() -> [RecordingLap] {
        guard !laps.isEmpty || elapsedTime > lapStartTime else { return [] }
        guard !laps.isEmpty else { return [] }

        var topicLaps = laps
        if elapsedTime > lapStartTime {
            topicLaps.append(
                RecordingLap(
                    index: topicLaps.count + 1,
                    startTime: lapStartTime,
                    endTime: elapsedTime
                )
            )
        }
        return topicLaps
    }

    private func topicSessions(
        from topicLaps: [RecordingLap],
        masterID: UUID,
        startDate: Date
    ) -> [SpeechSession] {
        topicLaps.compactMap { lap in
            let topicTranscript = transcriptForLap(lap)
            let topicWordSegments = wordSegmentsForLap(lap)
            let topicFillerEvents = fillerEventsForLap(lap)
            let topicResult = textFillerDetector.analyze(topicTranscript, wordSegments: topicWordSegments, audioEvents: topicFillerEvents)
            let topicDate = startDate.addingTimeInterval(lap.startTime)

            guard lap.duration > 0.5 || !topicTranscript.isEmpty else { return nil }

            let topicSegments = transcriptAnnotationMerger.merge(
                textResult: topicResult,
                wordSegments: topicWordSegments,
                audioEvents: topicFillerEvents
            )
            let topicInjectedFillers = topicSegments.filter { $0.word == "[filler]" }.count

            return SpeechSession(
                date: topicDate,
                title: "Topic \(lap.index)",
                kind: "topic",
                parentID: masterID,
                topicIndex: lap.index,
                duration: lap.duration,
                transcript: topicTranscript,
                fillerCount: topicResult.fillerCount + topicInjectedFillers,
                totalWords: topicResult.totalWords,
                highlightedSegments: topicSegments,
                fillerEvents: topicFillerEvents
            )
        }
    }

    private func transcriptForLap(_ lap: RecordingLap) -> String {
        wordSegments
            .filter { $0.end > lap.startTime && $0.start < lap.endTime }
            .map(\.word)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func wordSegmentsForLap(_ lap: RecordingLap) -> [WordSegment] {
        wordSegments
            .filter { $0.end > lap.startTime && $0.start < lap.endTime }
            .map {
                WordSegment(
                    word: $0.word,
                    start: max(0, $0.start - lap.startTime),
                    end: max(0, $0.end - lap.startTime),
                    confidence: $0.confidence
                )
            }
    }

    private func fillerEventsForLap(_ lap: RecordingLap) -> [FillerEvent] {
        fillerEvents
            .filter { $0.end > lap.startTime && $0.start < lap.endTime }
            .compactMap { event in
                let clippedStart = max(event.start, lap.startTime)
                let clippedEnd = min(event.end, lap.endTime)
                guard clippedEnd > clippedStart else { return nil }
                return FillerEvent(
                    start: clippedStart - lap.startTime,
                    end: clippedEnd - lap.startTime,
                    type: event.type,
                    confidence: event.confidence
                )
            }
    }
}

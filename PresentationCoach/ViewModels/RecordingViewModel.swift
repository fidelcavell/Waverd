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
    @Published var laps: [RecordingLap] = []
    @Published var analysis = AnalysisResult()
    @Published var errorMessage: String?

    private let audioEngine = AudioEngine()
    private let whisperRecognizer = WhisperRecognizer()
    private let fillerDetector = FillerWordDetector()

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

            let recognizer = whisperRecognizer
            audioEngine.setSpeechBufferHandler { [weak recognizer] buffer in
                recognizer?.append(buffer)
            }

            startDate = Date()
            try audioEngine.start()
            startElapsedTimer()

            isRecording = true
        } catch {
            await stopRuntime()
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

        await stopRuntime()

        transcript = whisperRecognizer.transcript
        wordSegments = whisperRecognizer.wordSegments
        refreshNLP()

        let finishedTranscript = transcript
        let finishedAnalysis = analysis
        let finishedDuration = elapsedTime
        let finishedStartDate = startDate ?? Date()
        // lastFillerResult is set by refreshNLP() above
        let masterSegments = lastFillerResult.map(toHighlightedSegments) ?? []

        let masterSession = SpeechSession(
            date: finishedStartDate,
            title: "Master Recording",
            kind: "master",
            duration: finishedDuration,
            transcript: finishedTranscript,
            fillerCount: finishedAnalysis.fillerCount,
            totalWords: finishedAnalysis.totalWords,
            highlightedSegments: masterSegments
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
        await stopRuntime()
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

    private func refreshNLP() {
        let result = fillerDetector.analyze(transcript)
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
        laps = []
        lapStartTime = 0
        analysis = AnalysisResult()
        lastFillerResult = nil
        whisperRecognizer.reset()
    }

    private func stopRuntime() async {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        audioEngine.stop()
        await whisperRecognizer.stop()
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
            let topicResult = fillerDetector.analyze(topicTranscript)
            let topicDate = startDate.addingTimeInterval(lap.startTime)

            guard lap.duration > 0.5 || !topicTranscript.isEmpty else { return nil }

            return SpeechSession(
                date: topicDate,
                title: "Topic \(lap.index)",
                kind: "topic",
                parentID: masterID,
                topicIndex: lap.index,
                duration: lap.duration,
                transcript: topicTranscript,
                fillerCount: topicResult.fillerCount,
                totalWords: topicResult.totalWords,
                highlightedSegments: toHighlightedSegments(from: topicResult)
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

    /// Converts a FillerResult into the Codable type stored in SpeechSession.
    private func toHighlightedSegments(from result: FillerResult) -> [HighlightedSegment] {
        result.highlighted.map { HighlightedSegment(word: $0.word, isFiller: $0.isFiller) }
    }
}

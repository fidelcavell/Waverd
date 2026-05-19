import Combine
import Foundation

struct RecordingLap: Identifiable, Equatable {
    let id = UUID()
    let index: Int
    let startTime: TimeInterval
    let endTime: TimeInterval
    let fallbackTranscript: String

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
    private let speechRecognizer = SpeechRecognizer()
    private let fillerDetector = FillerWordDetector()

    private var cancellables: Set<AnyCancellable> = []
    private var elapsedTimer: Timer?
    private var startDate: Date?
    private var lapStartTime: TimeInterval = 0
    private var lapTranscriptCheckpoint = ""

    init() {
        speechRecognizer.$transcript
            .receive(on: DispatchQueue.main)
            .sink { [weak self] transcript in
                Task { @MainActor in
                    self?.transcript = transcript
                    self?.refreshNLP()
                }
            }
            .store(in: &cancellables)

        speechRecognizer.$wordSegments
            .receive(on: DispatchQueue.main)
            .sink { [weak self] segments in
                Task { @MainActor in
                    self?.wordSegments = segments
                }
            }
            .store(in: &cancellables)

        speechRecognizer.$latestError
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                Task { @MainActor in
                    self?.errorMessage = error
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Model Preloading

    /// WhisperKit is loaded only after recording stops so live capture stays lightweight.
    func preloadModel() async {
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
            try await speechRecognizer.start()

            let recognizer = speechRecognizer
            audioEngine.setSpeechBufferHandler { [weak recognizer] buffer in
                recognizer?.append(buffer)
            }

            startDate = Date()
            try audioEngine.start()
            startElapsedTimer()

            // Only flip isRecording AFTER everything succeeded
            isRecording = true
        } catch {
            isLoadingModel = false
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

        let lapTranscript = transcriptSuffix(from: lapTranscriptCheckpoint, to: transcript)
        laps.append(
            RecordingLap(
                index: laps.count + 1,
                startTime: lapStartTime,
                endTime: elapsedTime,
                fallbackTranscript: lapTranscript
            )
        )
        lapStartTime = elapsedTime
        lapTranscriptCheckpoint = transcript
    }

    func stopRecording() async -> [SpeechSession] {
        guard isRecording || isStarting else { return [] }
        isRecording = false
        isStarting = true
        isLoadingModel = true
        let liveTranscriptBeforeFinalization = transcript
        defer {
            isStarting = false
            isLoadingModel = false
        }

        await stopRuntime()
        transcript = speechRecognizer.transcript
        wordSegments = speechRecognizer.wordSegments
        refreshNLP()

        let finishedTranscript = transcript
        let finishedAnalysis = analysis
        let finishedDuration = elapsedTime
        let finishedStartDate = startDate ?? Date()

        let masterSession = SpeechSession(
            date: finishedStartDate,
            title: "Master Recording",
            kind: "master",
            duration: finishedDuration,
            transcript: finishedTranscript,
            fillerCount: finishedAnalysis.fillerCount,
            totalWords: finishedAnalysis.totalWords,
            fillerRatio: finishedAnalysis.fillerRatio
        )

        guard masterSession.duration > 1 || !masterSession.transcript.isEmpty else { return [] }

        var sessions = [masterSession]
        let topicLaps = finalizedLaps(liveTranscriptBeforeFinalization: liveTranscriptBeforeFinalization)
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
                guard let viewModel = self, let startDate = viewModel.startDate else { return }
                viewModel.elapsedTime = Date().timeIntervalSince(startDate)
            }
        }
    }

    private func refreshNLP() {
        let filler = fillerDetector.analyze(transcript)
        analysis = AnalysisResult(
            fillerCount: filler.fillerCount,
            totalWords: filler.totalWords,
            fillerRatio: filler.fillerRatio
        )
    }

    private func resetSessionState() {
        elapsedTime = 0
        transcript = ""
        wordSegments = []
        laps = []
        lapStartTime = 0
        lapTranscriptCheckpoint = ""
        analysis = AnalysisResult()
        speechRecognizer.reset()
    }

    private func stopRuntime() async {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        audioEngine.stop()
        await speechRecognizer.stop()
    }

    private func finalizedLaps(liveTranscriptBeforeFinalization: String) -> [RecordingLap] {
        guard !laps.isEmpty else { return [] }

        var topicLaps = laps
        if elapsedTime > lapStartTime {
            topicLaps.append(
                RecordingLap(
                    index: topicLaps.count + 1,
                    startTime: lapStartTime,
                    endTime: elapsedTime,
                    fallbackTranscript: transcriptSuffix(
                        from: lapTranscriptCheckpoint,
                        to: liveTranscriptBeforeFinalization
                    )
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
            let topicAnalysis = fillerDetector.analyze(topicTranscript)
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
                fillerCount: topicAnalysis.fillerCount,
                totalWords: topicAnalysis.totalWords,
                fillerRatio: topicAnalysis.fillerRatio
            )
        }
    }

    private func transcriptForLap(_ lap: RecordingLap) -> String {
        let words = wordSegments
            .filter { segment in
                segment.end > lap.startTime && segment.start < lap.endTime
            }
            .map(\.word)

        let finalTranscript = words.joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return finalTranscript.isEmpty ? lap.fallbackTranscript : finalTranscript
    }

    private func transcriptSuffix(from checkpoint: String, to fullTranscript: String) -> String {
        if fullTranscript.hasPrefix(checkpoint) {
            return String(fullTranscript.dropFirst(checkpoint.count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return fullTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

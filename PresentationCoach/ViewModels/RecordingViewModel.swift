internal import Combine
import Foundation

@MainActor
final class RecordingViewModel: ObservableObject {
    @Published var isRecording = false
    @Published var isStarting = false
    @Published var elapsedTime: TimeInterval = 0
    @Published var transcript = ""
    @Published var wordSegments: [WordSegment] = []
    @Published var analysis = AnalysisResult()
    @Published var errorMessage: String?

    private let audioEngine = AudioEngine()
    private let speechRecognizer = SpeechRecognizer()
    private let fillerDetector = FillerWordDetector()

    private var cancellables: Set<AnyCancellable> = []
    private var elapsedTimer: Timer?
    private var startDate: Date?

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

    func startRecording() async {
        guard !isRecording, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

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
            isRecording = true
        } catch {
            stopRuntime()
            errorMessage = error.localizedDescription
        }
    }

    func stopRecording() -> SpeechSession? {
        guard isRecording || isStarting else { return nil }
        isRecording = false
        isStarting = false
        stopRuntime()
        refreshNLP()

        let session = SpeechSession(
            date: startDate ?? Date(),
            duration: elapsedTime,
            transcript: transcript,
            fillerCount: analysis.fillerCount,
            totalWords: analysis.totalWords,
            fillerRatio: analysis.fillerRatio
        )

        return session.duration > 1 || !session.transcript.isEmpty ? session : nil
    }

    private func startElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let startDate = self.startDate else { return }
                self.elapsedTime = Date().timeIntervalSince(startDate)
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
        analysis = AnalysisResult()
        speechRecognizer.reset()
    }

    private func stopRuntime() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        audioEngine.stop()
        speechRecognizer.stop()
    }
}

import SwiftData
import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var savedSessions: [SpeechSession] = []
    @ObservedObject var vm: RecordingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            stopwatch
            lapList
        }
        .task {
            // Preload Whisper model as soon as this screen appears
            await vm.preloadModel()
        }
        .alert(
            "Alert",
            isPresented: Binding(
                get: { vm.errorMessage != nil },
                set: { if !$0 { vm.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { vm.errorMessage = nil }
        } message: {
            Text(vm.errorMessage ?? "")
        }
    }

    private var stopwatch: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text(statusText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                Text(stopwatchText(vm.elapsedTime))
                    .font(.system(size: 56, weight: .semibold, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text("Topic \(vm.activeTopicIndex)  \(stopwatchText(vm.currentLapElapsedTime))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .opacity(vm.isRecording || !vm.laps.isEmpty ? 1 : 0)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 14) {
                Button {
                    vm.addLap()
                } label: {
                    Label("Lap", systemImage: "flag.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!vm.isRecording || vm.isLoadingModel || vm.isStarting)

                Button {
                    toggleRecording()
                } label: {
                    Label(vm.isRecording ? "Stop" : "Start", systemImage: vm.isRecording ? "stop.fill" : "mic.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(vm.isRecording ? .red : .blue)
                .disabled(vm.isLoadingModel || vm.isStarting)
            }

            if vm.isLoadingModel || vm.isStarting {
                ProgressView(vm.isLoadingModel ? "Finalizing" : "Starting")
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var lapList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(
                showingMasterTranscript ? "Transcript" : "Topics",
                systemImage: showingMasterTranscript ? "text.alignleft" : "flag"
            )
            .font(.headline)

            if showingMasterTranscript, let master = savedMasterSession {
                // No laps were used — show the full master transcript instead
                Text(master.transcript.isEmpty ? "No speech detected." : master.transcript)
                    .font(.body)
                    .foregroundStyle(master.transcript.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if vm.laps.isEmpty {
                Text(vm.isRecording ? "Tap Lap when a topic ends." : "Start recording to create topic laps.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if !vm.isRecording, !savedTopicSessions.isEmpty {
                ForEach(savedTopicSessions) { session in
                    NavigationLink {
                        SessionView(session: session)
                    } label: {
                        HStack {
                            Text(session.title)
                                .font(.body.weight(.medium))
                            Spacer()
                            Text(stopwatchText(session.duration))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
            } else {
                ForEach(vm.laps) { lap in
                    HStack {
                        Text("Topic \(lap.index)")
                            .font(.body.weight(.medium))
                        Spacer()
                        Text("\(stopwatchText(lap.startTime)) - \(stopwatchText(lap.endTime))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Computed Helpers

    private var savedTopicSessions: [SpeechSession] {
        savedSessions
            .filter { $0.kind == "topic" }
            .sorted { ($0.topicIndex ?? 0) < ($1.topicIndex ?? 0) }
    }

    private var savedMasterSession: SpeechSession? {
        savedSessions.first { $0.kind == "master" }
    }

    /// True when recording has stopped, sessions were saved, but no topic laps were created.
    private var showingMasterTranscript: Bool {
        !vm.isRecording
            && !savedSessions.isEmpty
            && savedTopicSessions.isEmpty
    }

    private var statusText: String {
        if vm.isLoadingModel { return "Finalizing with WhisperKit" }
        if vm.isStarting { return "Starting" }
        return vm.isRecording ? "Recording" : "Ready"
    }

    private func stopwatchText(_ time: TimeInterval) -> String {
        let totalSeconds = Int(time)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        let tenths = Int((time.truncatingRemainder(dividingBy: 1)) * 10)
        return String(format: "%02d:%02d.%01d", minutes, seconds, tenths)
    }

    private func toggleRecording() {
        if vm.isRecording {
            Task { @MainActor in
                let sessions = await vm.stopRecording()
                savedSessions = sessions
                for session in sessions {
                    modelContext.insert(session)
                }
                try? modelContext.save()
            }
        } else {
            Task { @MainActor in
                savedSessions = []
                await vm.startRecording()
            }
        }
    }
}

#Preview {
    ScrollView {
        RecordingView(vm: RecordingViewModel())
            .padding()
    }
}

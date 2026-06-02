import SwiftData
import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var savedSessions: [SpeechSession] = []
    @ObservedObject var vm: RecordingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            stopwatch
            transcriptPanel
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
            }
            .frame(maxWidth: .infinity)

            Button {
                toggleRecording()
            } label: {
                Label(vm.isRecording ? "Stop" : "Start", systemImage: vm.isRecording ? "stop.fill" : "mic.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(vm.isRecording ? .red : .blue)
            .disabled(vm.isLoadingModel || vm.isStarting)

            if vm.isLoadingModel || vm.isStarting {
                ProgressView(vm.isLoadingModel ? "Finalizing" : "Starting")
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(16)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }

    private var transcriptPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Transcript", systemImage: "text.alignleft")
                .font(.headline)

            if let master = savedSessions.first(where: { $0.kind == "master" }) {
                Text(master.transcript.isEmpty ? "No speech detected." : master.transcript)
                    .font(.body)
                    .foregroundStyle(master.transcript.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(vm.isRecording ? "Listening…" : "Start recording to see your transcript.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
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

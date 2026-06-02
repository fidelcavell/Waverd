import SwiftData
import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var savedSessions: [SpeechSession] = []
    @State private var audioPlayer = AudioPlayer()
    @State private var isSeeking = false
    @State private var seekValue: TimeInterval = 0
    @ObservedObject var vm: RecordingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            timerSection
            waveformSection
            controlSection
            transcriptPanel
        }
        .task {
            // Preload Whisper model as soon as this screen appears
            await vm.preloadModel()
        }
        .onChange(of: vm.isPaused) { _, paused in
            if paused, let url = vm.pendingAudioURL {
                audioPlayer.load(url: url)
            } else {
                if audioPlayer.isPlaying { audioPlayer.playPause() }
            }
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

    // MARK: - Timer

    private var timerSection: some View {
        VStack(spacing: 4) {
            Text(statusText)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .animation(.easeInOut(duration: 0.2), value: statusText)

            Text(stopwatchText(vm.elapsedTime))
                .font(.system(size: 64, weight: .semibold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.2), value: vm.elapsedTime)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Waveform

    private var waveformSection: some View {
        WaveformView(
            samples: vm.isPaused ? audioPlayer.waveformSamples : vm.waveformSamples,
            isActive: vm.isRecording,
            playedFraction: vm.isPaused && audioPlayer.duration > 0
                ? CGFloat(audioPlayer.currentTime / audioPlayer.duration)
                : 0
        )
        .frame(height: 72)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Controls

    @ViewBuilder
    private var controlSection: some View {
        if vm.isPaused {
            pausedControls
        } else {
            recordingControls
        }
    }

    /// Standard single Start / Stop button shown while idle or recording.
    private var recordingControls: some View {
        VStack(spacing: 10) {
            Button {
                if vm.isRecording {
                    vm.pauseRecording()
                } else {
                    Task { @MainActor in
                        savedSessions = []
                        await vm.startRecording()
                    }
                }
            } label: {
                Label(
                    vm.isRecording ? "Stop Recording" : "Start Recording",
                    systemImage: vm.isRecording ? "stop.fill" : "mic.fill"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(vm.isRecording ? .red : .blue)
            .disabled(vm.isLoadingModel || vm.isStarting)

            if vm.isLoadingModel || vm.isStarting {
                ProgressView(vm.isLoadingModel ? "Finalizing…" : "Starting…")
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(16)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    /// Three-button panel shown after the user taps Stop.
    private var pausedControls: some View {
        VStack(spacing: 12) {
            Text("What would you like to do?")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)

            // Audio preview
            audioPreview

            HStack(spacing: 12) {
                // Retry — discard everything and go back to idle
                Button {
                    vm.discardRecording()
                    savedSessions = []
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.title2.weight(.semibold))
                        Text("Retry")
                            .font(.subheadline.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.bordered)
                .tint(.orange)
                .disabled(vm.isStarting || vm.isLoadingModel)

                // Resume — restart mic and keep going
                Button {
                    Task { @MainActor in
                        await vm.resumeRecording()
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "mic.fill")
                            .font(.title2.weight(.semibold))
                        Text("Resume")
                            .font(.subheadline.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.bordered)
                .tint(.blue)
                .disabled(vm.isStarting || vm.isLoadingModel)

                // Submit — process and save
                Button {
                    Task { @MainActor in
                        let sessions = await vm.stopRecording()
                        savedSessions = sessions
                        for session in sessions {
                            modelContext.insert(session)
                        }
                        try? modelContext.save()
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title2.weight(.semibold))
                        Text("Submit")
                            .font(.subheadline.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .disabled(vm.isStarting || vm.isLoadingModel)
            }

            if vm.isLoadingModel || vm.isStarting {
                ProgressView(vm.isLoadingModel ? "Finalizing…" : "Starting…")
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(16)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    /// Inline scrubber + play/pause shown inside the paused panel.
    /// The waveform above already shows playback position via playedFraction.
    private var audioPreview: some View {
        VStack(spacing: 8) {
            // Scrubber + time labels
            HStack(spacing: 6) {
                Text(formatTime(isSeeking ? seekValue : audioPlayer.currentTime))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 38, alignment: .leading)

                Slider(
                    value: Binding(
                        get: { isSeeking ? seekValue : audioPlayer.currentTime },
                        set: { seekValue = $0 }
                    ),
                    in: 0...max(1, audioPlayer.duration)
                ) { editing in
                    if editing { seekValue = audioPlayer.currentTime }
                    else { audioPlayer.seek(to: seekValue) }
                    isSeeking = editing
                }

                Text(formatTime(audioPlayer.duration))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 38, alignment: .trailing)
            }

            // Play / Pause
            Button {
                audioPlayer.playPause()
            } label: {
                Image(
                    systemName: audioPlayer.isPlaying
                        ? "pause.circle.fill"
                        : "play.circle.fill"
                )
                .font(.system(size: 38))
                .foregroundStyle(.blue)
                .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(Color(.underPageBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Transcript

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
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Helpers

    private var statusText: String {
        if vm.isLoadingModel { return "Finalizing with WhisperKit" }
        if vm.isStarting { return "Starting" }
        if vm.isPaused { return "Paused" }
        return vm.isRecording ? "Recording" : "Ready"
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let t = max(0, Int(time))
        return String(format: "%d:%02d", t / 60, t % 60)
    }

    private func stopwatchText(_ time: TimeInterval) -> String {
        let totalSeconds = Int(time)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        let tenths = Int((time.truncatingRemainder(dividingBy: 1)) * 10)
        return String(format: "%02d:%02d.%01d", minutes, seconds, tenths)
    }
}

#Preview {
    ScrollView {
        RecordingView(vm: RecordingViewModel())
            .padding()
    }
}

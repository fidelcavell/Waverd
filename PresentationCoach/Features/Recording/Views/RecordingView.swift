import AppKit
import SwiftData
import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var savedSessions: [SpeechSession] = []
    @State private var audioPlayer = AudioPlayer()
    @State private var window: NSWindow?
    @ObservedObject var vm: RecordingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            timerSection
            waveformSection
            controlSection

            if !vm.isPIPMode {
                transcriptPanel
            }
        }
        .background(WindowAccessor(window: $window))
        .onChange(of: vm.isPIPMode) { _, isPIP in
            window?.level = isPIP ? .floating : .normal
        }
        .task {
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
        SectionCard {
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

                // Keynote slide indicator
                keynoteIndicator
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
    }

    @ViewBuilder
    private var keynoteIndicator: some View {
        if vm.isRecording || vm.isPaused {
            if vm.isKeynoteActive, let slide = vm.keynoteSlide {
                Label("Slide \(slide)", systemImage: "rectangle.on.rectangle")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.green.opacity(0.85), in: Capsule())
                    .transition(.scale.combined(with: .opacity))
            } else {
                Label("Keynote not detected", systemImage: "rectangle.on.rectangle.slash")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .transition(.opacity)
            }
        }
    }

    // MARK: - Waveform

    @ViewBuilder
    private var waveformSection: some View {
        if vm.isPaused {
            // Interactive scrubber — tap / drag to seek
            WaveformView(
                samples: audioPlayer.waveformSamples,
                currentTime: audioPlayer.currentTime,
                duration: audioPlayer.duration,
                onSeek: { audioPlayer.seek(to: $0) }
            )
            .frame(height: 80)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 6)
            .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .transition(.opacity)
        } else {
            // Live recording waveform
            WaveformView(samples: vm.waveformSamples, isActive: vm.isRecording)
                .frame(height: 72)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .transition(.opacity)
        }
    }

    // MARK: - Controls

    @ViewBuilder
    private var controlSection: some View {
        if vm.isWaitingForKeynote {
            waitingControls
        } else if vm.isPaused {
            pausedControls
        } else {
            recordingControls
        }
    }

    private var waitingControls: some View {
        SectionCard {
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                    .padding(.top, 8)

                VStack(spacing: 4) {
                    Text("Waiting for Keynote...")
                        .font(.headline)
                    Text("Open your presentation, play it in presentation mode, and start presenting.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 12) {
                    Button("Cancel") {
                        vm.cancelWaiting()
                    }
                    .buttonStyle(.bordered)
                    
                    Button("Select Keynote File") {
                        vm.openKeynoteFile()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .transition(.opacity)
    }

    private var recordingControls: some View {
        SectionCard {
            VStack(spacing: 10) {
                Button {
                    if vm.isRecording {
                        vm.pauseRecording()
                    } else {
                        savedSessions = []
                        vm.startRecordingFlow()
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
        }
    }

    private var pausedControls: some View {
        SectionCard {
            VStack(spacing: 12) {
                Text("What would you like to do?")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)

                // Audio preview — play/pause only; scrubbing is on the waveform above
                Button {
                    audioPlayer.playPause()
                } label: {
                    Image(
                        systemName: audioPlayer.isPlaying
                            ? "pause.circle.fill"
                            : "play.circle.fill"
                    )
                    .font(.system(size: 44))
                    .foregroundStyle(.blue)
                    .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)

                HStack(spacing: 12) {
                    ActionButton(
                        title: "Retry",
                        icon: "arrow.counterclockwise",
                        tint: .orange
                    ) {
                        vm.discardRecording()
                        savedSessions = []
                    }
                    .disabled(vm.isStarting || vm.isLoadingModel)

                    ActionButton(
                        title: "Resume",
                        icon: "mic.fill",
                        tint: .blue
                    ) {
                        Task { @MainActor in await vm.resumeRecording() }
                    }
                    .disabled(vm.isStarting || vm.isLoadingModel)

                    ActionButton(
                        title: "Submit",
                        icon: "checkmark.circle.fill",
                        tint: .green,
                        style: .borderedProminent
                    ) {
                        Task { @MainActor in
                            let sessions = await vm.stopRecording()
                            savedSessions = sessions
                            for session in sessions { modelContext.insert(session) }
                            try? modelContext.save()
                        }
                    }
                    .disabled(vm.isStarting || vm.isLoadingModel)
                }

                if vm.isLoadingModel || vm.isStarting {
                    ProgressView(vm.isLoadingModel ? "Finalizing…" : "Starting…")
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: - Transcript

    private var transcriptPanel: some View {
        TranscriptCard(
            session: savedSessions.first(where: { $0.kind == "master" }),
            placeholder: vm.isRecording ? "Listening…" : "Start recording to see your transcript."
        )
    }

    // MARK: - Helpers

    private var statusText: String {
        if vm.isLoadingModel { return "Finalizing with WhisperKit" }
        if vm.isStarting { return "Starting" }
        if vm.isPaused { return "Paused" }
        return vm.isRecording ? "Recording" : "Ready"
    }

    private func stopwatchText(_ time: TimeInterval) -> String {
        let totalSeconds = Int(time)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        let tenths = Int((time.truncatingRemainder(dividingBy: 1)) * 10)
        return String(format: "%02d:%02d.%01d", minutes, seconds, tenths)
    }
}

// MARK: - ActionButton

/// Compact icon + label button used in the paused controls row.
private struct ActionButton: View {
    let title: String
    let icon: String
    let tint: Color
    var style: ButtonStyle = .bordered
    let action: () -> Void

    enum ButtonStyle { case bordered, borderedProminent }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title2.weight(.semibold))
                Text(title)
                    .font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .modify {
            switch style {
            case .bordered:          $0.buttonStyle(.bordered).tint(tint)
            case .borderedProminent: $0.buttonStyle(.borderedProminent).tint(tint)
            }
        }
    }
}

// MARK: - View helper

private extension View {
    func modify<V: View>(@ViewBuilder _ transform: (Self) -> V) -> V {
        transform(self)
    }
}

#Preview {
    ScrollView {
        RecordingView(vm: RecordingViewModel())
            .padding()
    }
}

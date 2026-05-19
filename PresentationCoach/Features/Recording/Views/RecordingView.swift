import SwiftData
import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @ObservedObject var vm: RecordingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            LiveMetricsView(vm: vm)
            TranscriptView(segments: vm.wordSegments, transcript: vm.transcript)
            coachingSummary
        }
        .task {
            // Preload Whisper model as soon as this screen appears
            await vm.preloadModel()
        }
        .alert(
            "SpeechCoach needs access",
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

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(vm.isRecording ? "Live coaching" : vm.isLoadingModel ? "Loading model..." : "Ready to coach")
                        .font(.title2.weight(.bold))
                    Text(durationText)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Record button — shows spinner while model loads or starting
                ZStack {
                    if vm.isLoadingModel || vm.isStarting {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .frame(width: 54, height: 54)
                            .background(.gray, in: Circle())
                    } else {
                        Button {
                            toggleRecording()
                        } label: {
                            Image(systemName: vm.isRecording ? "stop.fill" : "mic.fill")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 54, height: 54)
                                .background(vm.isRecording ? .red : .blue, in: Circle())
                        }
                        .accessibilityLabel(vm.isRecording ? "Stop recording" : "Start recording")
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: vm.isLoadingModel)
                .animation(.easeInOut(duration: 0.2), value: vm.isStarting)
            }

            HStack(spacing: 10) {
                StatPill(title: "Fillers", value: "\(vm.analysis.fillerCount)", unit: "words")
                StatPill(title: "Rate", value: "\(Int(vm.analysis.fillerRatio * 100))", unit: "%")
                StatPill(title: "Total", value: "\(vm.analysis.totalWords)", unit: "words")
            }
        }
    }

    private var coachingSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Filler Word Summary", systemImage: "text.badge.checkmark")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                SignalTile(title: "Filler words", value: "\(vm.analysis.fillerCount)", tint: .red)
                SignalTile(title: "Total words", value: "\(vm.analysis.totalWords)", tint: .blue)
            }
        }
    }

    private var durationText: String {
        let minutes = Int(vm.elapsedTime) / 60
        let seconds = Int(vm.elapsedTime) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func toggleRecording() {
        if vm.isRecording {
            if let session = vm.stopRecording() {
                modelContext.insert(session)
                try? modelContext.save()
            }
        } else {
            Task {
                await vm.startRecording()
            }
        }
    }
}

private struct StatPill: View {
    let title: String
    let value: String
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.headline.monospacedDigit())
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct SignalTile: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer()
            Circle()
                .fill(tint)
                .frame(width: 10, height: 10)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    ScrollView {
        RecordingView(vm: RecordingViewModel())
            .padding()
    }
}

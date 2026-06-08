import SwiftUI

struct RecordingHeaderView: View {
    @ObservedObject var vm: RecordingViewModel

    var body: some View {
        VStack(spacing: 24) {
            Text(vm.presentationTitle)
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(Color.Text.onDefault)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(stopwatchText(vm.elapsedTime))
                .font(.system(size: 64, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.Text.onDefault)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.2), value: vm.elapsedTime)

            keynoteIndicator
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var keynoteIndicator: some View {
        if vm.isRecording || vm.isPaused || vm.isWaitingForKeynote {
            if let slide = vm.keynoteSlide {
                Label("Slide \(String(format: "%02d", slide))", systemImage: "rectangle.on.rectangle")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.Brand.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.Brand.tertiary, in: Capsule())
                    .transition(.scale.combined(with: .opacity))
            } else {
                Label("Keynote not detected", systemImage: "rectangle.on.rectangle.slash")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .transition(.opacity)
            }
        }
    }

    private func stopwatchText(_ time: TimeInterval) -> String {
        let totalSeconds = Int(time)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d : %02d", minutes, seconds)
    }
}

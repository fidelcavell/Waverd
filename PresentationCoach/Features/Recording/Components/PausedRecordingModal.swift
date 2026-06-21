import SwiftUI

struct PausedRecordingModal: View {
    @ObservedObject var vm: RecordingViewModel
    @Binding var isShowingDeleteConfirmation: Bool
    @Binding var isShowingSaveConfirmation: Bool
    
    let slideCoveredText: String
    let message: String
    let onResume: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: Icon.pause)
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(Color.Brand.primary)
                .frame(width: 74, height: 74)
                .background(Color.Brand.tertiary, in: RoundedRectangle(cornerRadius: Radius.mediumCornerSize))
            
            VStack(spacing: 6) {
                Text("Recording Paused")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(Color.Text.onDefault)
                
                Text(message)
                    .font(.bodyRegular)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 316)
            }
            
            HStack(spacing: 14) {
                PausedMetricCard(title: "Time Recorded", value: compactTimeText(vm.elapsedTime))
                PausedMetricCard(title: "Slide Covered", value: slideCoveredText)
            }
            
            Button {
                onResume()
            } label: {
                Label("Resume", systemImage: Icon.playCircle)
                    .font(.bodySemibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(Color.Brand.primary, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
            
            HStack(spacing: 12) {
                ModalActionButton(
                    title: "Start Over",
                    icon: Icon.startOver,
                    foreground: Color.Feedback.onDanger,
                    background: Color.Feedback.onDanger.opacity(0.18)
                ) {
                    isShowingDeleteConfirmation = true
                }
                
                ModalActionButton(
                    title: "Save and Analyze",
                    icon: Icon.save,
                    foreground: Color.Text.onDefault,
                    background: Color(.controlBackgroundColor)
                ) {
                    isShowingSaveConfirmation = true
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 28)
        .frame(width: 386)
        .background(Color.Surface.background, in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
        .shadow(color: .black.opacity(0.18), radius: 28, y: 14)
    }
    
    private func compactTimeText(_ time: TimeInterval) -> String {
        let totalSeconds = Int(time)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

private struct PausedMetricCard: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.bodyRegular)
                .foregroundStyle(.secondary)
            
            Text(value)
                .font(.title3Semibold)
                .foregroundStyle(Color.Text.onDefault)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 78)
        .background(Color.white.opacity(0.58), in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
    }
}

private struct ModalActionButton: View {
    let title: String
    let icon: String
    let foreground: Color
    let background: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.bodySemibold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(background, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

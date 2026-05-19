import SwiftUI

struct LiveMetricsView: View {
    @ObservedObject var vm: RecordingViewModel

    var body: some View {
        MetricCard(title: "Filler Words", systemImage: "text.badge.checkmark", color: .red) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(vm.analysis.fillerCount)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(.red)
                        .monospacedDigit()
                    Text(vm.analysis.fillerCount == 1 ? "filler" : "fillers")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: vm.analysis.fillerRatio, total: 1)
                    .tint(.red)

                HStack {
                    Label("\(vm.analysis.totalWords) words", systemImage: "textformat")
                    Spacer()
                    Text("\(Int(vm.analysis.fillerRatio * 100))%")
                        .monospacedDigit()
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
    }
}

private struct MetricCard<Content: View>: View {
    let title: String
    let systemImage: String
    let color: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                    .foregroundStyle(color)
                Spacer()
            }

            content
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    LiveMetricsView(vm: RecordingViewModel())
}

import SwiftUI

struct SessionView: View {
    let session: SpeechSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                summaryGrid

                VStack(alignment: .leading, spacing: 10) {
                    Label("Transcript", systemImage: "text.quote")
                        .font(.headline)
                    Text(session.transcript.isEmpty ? "No transcript captured." : session.transcript)
                        .foregroundStyle(session.transcript.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(
            session.date.formatted(
                .dateTime.month().day().hour().minute()
            )
        )
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summaryGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            DetailMetric(title: "Duration", value: "\(Int(session.duration)) sec", color: .blue)
            DetailMetric(title: "Fillers", value: "\(session.fillerCount)", color: .red)
            DetailMetric(title: "Filler rate", value: "\(Int(session.fillerRatio * 100))%", color: .orange)
            DetailMetric(title: "Total words", value: "\(session.totalWords)", color: .teal)
        }
    }
}

private struct DetailMetric: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    SessionView(session: SpeechSession())
}

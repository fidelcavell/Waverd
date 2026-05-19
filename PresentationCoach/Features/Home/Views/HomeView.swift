import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SpeechSession.date, order: .reverse) private var sessions: [SpeechSession]
    @StateObject private var viewModel = RecordingViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    RecordingView(vm: viewModel)

                    if !sessions.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Recent Sessions")
                                .font(.title2.weight(.semibold))

                            ForEach(sessions) { session in
                                NavigationLink {
                                    SessionView(session: session)
                                } label: {
                                    SessionRow(session: session)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("PresentationCoach")
        }
    }
}

private struct SessionRow: View {
    let session: SpeechSession

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform.and.mic")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(.indigo, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(session.date, format: .dateTime.month().day().hour().minute())
                    .font(.headline)
                Text("\(Int(session.duration)) sec - \(session.fillerCount) fillers - \(Int(session.fillerRatio * 100))%")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    HomeView()
        .modelContainer(for: SpeechSession.self, inMemory: true)
}

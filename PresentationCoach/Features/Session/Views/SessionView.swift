import SwiftData
import SwiftUI

struct SessionView: View {
    let session: SpeechSession

    @Query private var topicSessions: [SpeechSession]
    @State private var audioPlayer = AudioPlayer()

    init(session: SpeechSession) {
        self.session = session
        let parentID = session.id
        _topicSessions = Query(
            filter: #Predicate<SpeechSession> {
                $0.kind == "topic" && $0.parentID == parentID
            },
            sort: \SpeechSession.topicIndex
        )
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                summaryGrid

                if session.audioFileURL != nil {
                    AudioPlayerCard(player: audioPlayer)
                }

                if !topicSessions.isEmpty {
                    topicList
                }

                transcriptCard
            }
            .padding()
        }
        .background(Color(.windowBackgroundColor))
        .navigationTitle(session.title)
        .onAppear {
            if let url = session.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
        .onDisappear {
            if audioPlayer.isPlaying { audioPlayer.playPause() }
        }
    }

    // MARK: - Summary grid

    private var summaryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
            DetailMetric(title: "Duration", value: "\(Int(session.duration)) sec", color: .blue)
            DetailMetric(title: "Fillers",  value: "\(session.fillerCount)",        color: .red)
            DetailMetric(title: "Words",    value: "\(session.totalWords)",         color: .teal)
        }
    }

    // MARK: - Topic list (master sessions only)

    private var topicList: some View {
        SectionCard(cornerRadius: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Label("Topics", systemImage: "list.number")
                    .font(.headline)

                ForEach(topicSessions) { topic in
                    NavigationLink {
                        SessionView(session: topic)
                    } label: {
                        TopicRow(session: topic)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Transcript card

    private var transcriptCard: some View {
        SectionCard(cornerRadius: 8) {
            VStack(alignment: .leading, spacing: 10) {
                Label("Transcript", systemImage: "text.quote")
                    .font(.headline)

                if session.transcript.isEmpty {
                    Text("No transcript captured.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(highlightedTranscript)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    // MARK: - Highlighted transcript

    private var highlightedTranscript: AttributedString {
        let segments = session.highlightedSegments
        guard !segments.isEmpty else { return AttributedString() }

        var attributed = AttributedString()
        for (index, segment) in segments.enumerated() {
            var part = AttributedString(segment.word)
            if segment.isFiller {
                part.foregroundColor = .red
                part.backgroundColor = .red.opacity(0.12)
            } else if segment.word == "[pause]" {
                part.foregroundColor = .gray
            }
            attributed.append(part)
            if index < segments.count - 1 {
                attributed.append(AttributedString(" "))
            }
        }
        return attributed
    }
}

// MARK: - Topic row

private struct TopicRow: View {
    let session: SpeechSession

    var body: some View {
        HStack(spacing: 12) {
            Text("\(session.topicIndex ?? 0)")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(.orange, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(session.title)
                    .font(.headline)
                Text("\(Int(session.duration)) sec · \(session.fillerCount) fillers · \(session.totalWords) words")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .background(Color(.underPageBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    SessionView(session: SpeechSession())
}

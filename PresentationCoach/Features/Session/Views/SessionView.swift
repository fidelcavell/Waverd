import SwiftData
import SwiftUI

struct SessionView: View {
    let session: SpeechSession

    @Query private var topicSessions: [SpeechSession]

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
            }
            attributed.append(part)
            if index < segments.count - 1 {
                attributed.append(AttributedString(" "))
            }
        }
        return attributed
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                summaryGrid

                if !topicSessions.isEmpty {
                    topicList
                }

                if !session.fillerEvents.isEmpty {
                    fillerEventsCard
                }

                transcriptCard
            }
            .padding()
        }
        .background(Color(.windowBackgroundColor))
        .navigationTitle(session.title)
    }

    // MARK: - Summary grid

    private var summaryGrid: some View {
        let columns = [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ]

        return LazyVGrid(columns: columns, spacing: 10) {
            DetailMetric(title: "Duration", value: "\(Int(session.duration)) sec", color: .blue)
            DetailMetric(title: "Fillers", value: "\(session.fillerCount)", color: .red)
            DetailMetric(title: "Total words", value: "\(session.totalWords)", color: .teal)
        }
    }

    // MARK: - Topic list (master only)

    private var topicList: some View {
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
        .padding(14)
        .background(
            Color(.controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }

    // MARK: - Filler events

    private var fillerEventsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Filler Events", systemImage: "waveform.badge.exclamationmark")
                .font(.headline)

            ForEach(session.fillerEvents.sorted { $0.start < $1.start }) { event in
                FillerEventRow(event: event)
            }
        }
        .padding(14)
        .background(
            Color(.controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }

    // MARK: - Transcript card

    private var transcriptCard: some View {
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
        .padding(14)
        .background(
            Color(.controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }
}

// MARK: - Filler event row

private struct FillerEventRow: View {
    let event: FillerEvent

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: iconName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(eventColor, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(event.type.displayName)
                    .font(.body.weight(.medium))
                Text("\(timestamp(event.start)) - \(timestamp(event.end)) · \(Int(event.confidence * 100))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Spacer()
        }
        .padding(10)
        .background(
            Color(.underPageBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }

    private var iconName: String {
        switch event.type {
        case .eee:
            return "waveform"
        case .umm:
            return "ellipsis.message"
        case .hmm:
            return "brain.head.profile"
        case .pause:
            return "pause.fill"
        }
    }

    private var eventColor: Color {
        switch event.type {
        case .eee:
            return .purple
        case .umm:
            return .orange
        case .hmm:
            return .indigo
        case .pause:
            return .gray
        }
    }

    private func timestamp(_ time: TimeInterval) -> String {
        let totalTenths = Int((time * 10).rounded())
        let minutes = totalTenths / 600
        let seconds = (totalTenths / 10) % 60
        let tenths = totalTenths % 10
        return String(format: "%02d:%02d.%01d", minutes, seconds, tenths)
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
        .background(
            Color(.underPageBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }
}

// MARK: - Detail metric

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

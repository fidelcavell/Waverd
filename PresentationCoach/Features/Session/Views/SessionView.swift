import SwiftData
import SwiftUI

struct SessionView: View {
    let session: SpeechSession

    @Query private var topicSessions: [SpeechSession]
    @State private var audioPlayer = AudioPlayer()
    @State private var isSeeking = false
    @State private var seekValue: TimeInterval = 0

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

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                summaryGrid

                if session.audioFileURL != nil {
                    playerCard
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

    // MARK: - Player card

    private var playerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Playback", systemImage: "waveform")
                .font(.headline)

            // Waveform — bars change color at the playhead position
            WaveformView(
                samples: audioPlayer.waveformSamples,
                isActive: false,
                playedFraction: audioPlayer.duration > 0
                    ? CGFloat(audioPlayer.currentTime / audioPlayer.duration)
                    : 0
            )
            .frame(height: 64)

            // Scrubber + time labels
            HStack(spacing: 8) {
                Text(formatTime(isSeeking ? seekValue : audioPlayer.currentTime))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 44, alignment: .leading)

                Slider(
                    value: Binding(
                        get: { isSeeking ? seekValue : audioPlayer.currentTime },
                        set: { seekValue = $0 }
                    ),
                    in: 0...max(1, audioPlayer.duration)
                ) { editing in
                    if editing {
                        seekValue = audioPlayer.currentTime
                    } else {
                        audioPlayer.seek(to: seekValue)
                    }
                    isSeeking = editing
                }

                Text(formatTime(audioPlayer.duration))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 44, alignment: .trailing)
            }

            // Play / Pause button
            Button {
                audioPlayer.playPause()
            } label: {
                Image(
                    systemName: audioPlayer.isPlaying
                        ? "pause.circle.fill"
                        : "play.circle.fill"
                )
                .font(.system(size: 48))
                .foregroundStyle(.blue)
                .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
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

    // MARK: - Helpers

    private func formatTime(_ time: TimeInterval) -> String {
        let t = max(0, Int(time))
        return String(format: "%d:%02d", t / 60, t % 60)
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

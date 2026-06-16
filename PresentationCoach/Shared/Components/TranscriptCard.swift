import SwiftUI

/// Displays a session transcript with filler-word highlighting and [pause] markers.
/// Shared between `RecordingView` (post-processing state) and `SessionView`.
struct TranscriptCard: View {
    /// The session whose transcript to render. Pass `nil` to show the placeholder.
    let session: TranscriptProvider?
    /// Text shown when `session` is nil or the transcript is empty.
    let placeholder: String

    var body: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 10) {
                Label("Transcript", systemImage: "text.quote")
                    .font(.headline)

                Group {
                    if let session, !session.transcript.isEmpty {
                        Text(highlightedTranscript(for: session))
                    } else {
                        Text(placeholder)
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Highlighted text

    private func highlightedTranscript(for session: TranscriptProvider) -> AttributedString {
        let segments = session.highlightedSegments
        guard !segments.isEmpty else { return AttributedString(session.transcript) }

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

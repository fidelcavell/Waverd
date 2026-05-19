import SwiftUI

struct TranscriptView: View {
    let segments: [WordSegment]
    let transcript: String
    private let fillerSet = FillerWordDetector.defaultFillers

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Transcript", systemImage: "text.quote")
                .font(.headline)

            ScrollView {
                if segments.isEmpty && transcript.isEmpty {
                    Text("Start speaking and your transcript will appear here.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if segments.isEmpty {
                    Text(transcript)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    highlightedText
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(minHeight: 120, maxHeight: 220)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var highlightedText: Text {
        segments.reduce(Text("")) { result, segment in
            let normalized = segment.word.lowercased()
            let isFiller = fillerSet.contains(normalized)
            let text = Text(segment.word + " ")

            if isFiller {
                return result + text.foregroundStyle(.red).bold().underline()
            } else {
                return result + text.foregroundStyle(.primary)
            }
        }
    }
}

#Preview {
    TranscriptView(segments: [], transcript: "")
}

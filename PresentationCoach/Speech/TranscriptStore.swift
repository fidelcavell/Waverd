import Foundation

struct TranscriptStore {
    private(set) var segments: [WordSegment] = []

    var text: String {
        segments.map(\.word).joined(separator: " ")
    }

    mutating func replace(with segments: [WordSegment]) {
        self.segments = segments
    }
}

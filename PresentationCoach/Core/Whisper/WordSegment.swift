import Foundation

struct WordSegment: Identifiable, Hashable {
    let id = UUID()
    let word: String
    let start: TimeInterval
    let end: TimeInterval
    let confidence: Float
}

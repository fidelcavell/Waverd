import Foundation

struct WordSegment: Identifiable, Hashable {
    let id = UUID()
    let word: String
    let start: TimeInterval
    let end: TimeInterval
    let confidence: Float

    func shifted(by offset: TimeInterval) -> WordSegment {
        WordSegment(
            word: word,
            start: max(0, start - offset),
            end: max(0, end - offset),
            confidence: confidence
        )
    }
}

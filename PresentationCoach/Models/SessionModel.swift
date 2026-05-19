import Foundation
import SwiftData

@Model
final class SpeechSession {
    var id: UUID = UUID()
    var date: Date = Date()
    var duration: TimeInterval = 0
    var transcript: String = ""

    var fillerCount: Int = 0
    var totalWords: Int = 0
    var fillerRatio: Double = 0

    init(
        date: Date = Date(),
        duration: TimeInterval = 0,
        transcript: String = "",
        fillerCount: Int = 0,
        totalWords: Int = 0,
        fillerRatio: Double = 0
    ) {
        self.date = date
        self.duration = duration
        self.transcript = transcript
        self.fillerCount = fillerCount
        self.totalWords = totalWords
        self.fillerRatio = fillerRatio
    }
}

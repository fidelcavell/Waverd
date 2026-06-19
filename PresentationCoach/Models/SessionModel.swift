import Foundation
import SwiftData

// Stored as a JSON-encoded array in SpeechSession.
// Keeping it as a plain Codable struct (not a SwiftData @Model) avoids
// a relationship migration and lets us encode/decode cheaply.
struct HighlightedSegment: Codable {
    let word: String
    let isFiller: Bool
}

@Model
final class SpeechSession {
    var id: UUID = UUID()
    var date: Date = Date()
    var title: String = "Master Recording"
    var kind: String = "master"
    var parentID: UUID?
    var topicIndex: Int?
    var slideNumber: Int?
    var duration: TimeInterval = 0
    var transcript: String = ""
    var fillerCount: Int = 0
    var totalWords: Int = 0
    
    var keynotePath: String = ""

    // JSON-encoded [HighlightedSegment]. Using Data keeps SwiftData happy
    // (no unsupported types) and avoids a separate relationship.
    var highlightedSegmentsData: Data = Data()
    var fillerEventsData: Data = Data()
    var audioFileURL: URL?

    // Convenience accessor — decodes on the fly (cheap for typical transcript lengths).
    var highlightedSegments: [HighlightedSegment] {
        (try? JSONDecoder().decode([HighlightedSegment].self, from: highlightedSegmentsData)) ?? []
    }

    var fillerEvents: [FillerEvent] {
        (try? JSONDecoder().decode([FillerEvent].self, from: fillerEventsData)) ?? []
    }

    init(
        date: Date = Date(),
        title: String = "Master Recording",
        kind: String = "master",
        parentID: UUID? = nil,
        topicIndex: Int? = nil,
        slideNumber: Int? = nil,
        duration: TimeInterval = 0,
        transcript: String = "",
        fillerCount: Int = 0,
        totalWords: Int = 0,
        keynotePath: String = "",
        highlightedSegments: [HighlightedSegment] = [],
        fillerEvents: [FillerEvent] = [],
        audioFileURL: URL? = nil
    ) {
        self.date = date
        self.title = title
        self.kind = kind
        self.parentID = parentID
        self.topicIndex = topicIndex
        self.slideNumber = slideNumber
        self.duration = duration
        self.transcript = transcript
        self.fillerCount = fillerCount
        self.totalWords = totalWords
        self.keynotePath = keynotePath
        self.highlightedSegmentsData = (try? JSONEncoder().encode(highlightedSegments)) ?? Data()
        self.fillerEventsData = (try? JSONEncoder().encode(fillerEvents)) ?? Data()
        self.audioFileURL = audioFileURL
    }
}

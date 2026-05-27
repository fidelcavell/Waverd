import Foundation

struct TranscriptSegment: Identifiable, Codable, Hashable {
    var id = UUID()
    let start: TimeInterval
    let end: TimeInterval
    let text: String
}

enum FillerType: String, Codable, CaseIterable, Hashable {
    case eee
    case umm
    case hmm
    case pause

    var displayName: String {
        switch self {
        case .eee:
            return "Eee"
        case .umm:
            return "Umm"
        case .hmm:
            return "Hmm"
        case .pause:
            return "Pause"
        }
    }

    var transcriptToken: String {
        switch self {
        case .eee:
            return "[eee]"
        case .umm:
            return "[umm]"
        case .hmm:
            return "[hmm]"
        case .pause:
            return "[pause]"
        }
    }
}

struct FillerEvent: Identifiable, Codable, Hashable {
    var id = UUID()
    let start: TimeInterval
    let end: TimeInterval
    let type: FillerType
    let confidence: Float

    var duration: TimeInterval {
        max(0, end - start)
    }

    func shifted(by offset: TimeInterval) -> FillerEvent {
        FillerEvent(
            start: max(0, start - offset),
            end: max(0, end - offset),
            type: type,
            confidence: confidence
        )
    }
}

struct AnnotatedTranscript: Equatable {
    let segments: [TranscriptSegment]
    let fillerEvents: [FillerEvent]

    init(
        segments: [TranscriptSegment] = [],
        fillerEvents: [FillerEvent] = []
    ) {
        self.segments = segments
        self.fillerEvents = fillerEvents
    }

    var timeline: [AnnotatedTranscriptItem] {
        let transcriptItems = segments.map(AnnotatedTranscriptItem.transcript)
        let fillerItems = fillerEvents.map(AnnotatedTranscriptItem.filler)
        return (transcriptItems + fillerItems).sorted { $0.start < $1.start }
    }
}

enum AnnotatedTranscriptItem: Equatable {
    case transcript(TranscriptSegment)
    case filler(FillerEvent)

    var start: TimeInterval {
        switch self {
        case .transcript(let segment):
            return segment.start
        case .filler(let event):
            return event.start
        }
    }
}

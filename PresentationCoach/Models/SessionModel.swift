import Foundation
import SwiftData

struct HighlightedSegment: Codable {
    let word: String
    let isFiller: Bool
    var start: TimeInterval?
    var end: TimeInterval?
}

protocol TranscriptProvider {
    var transcript: String { get }
    var highlightedSegments: [HighlightedSegment] { get }
    var fillerCount: Int { get }
    var totalWords: Int { get }
    var fillerEvents: [FillerEvent] { get }
}

// MARK: - PresentationSession

@Model
final class PresentationSession {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    var title: String = ""
    var keynotePath: String = ""
    var firstSlide: Int = 1
    var lastSlide: Int = 1
    var isPinned: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \FullAttempt.presentation)
    var fullAttempts: [FullAttempt] = []

    @Relationship(deleteRule: .cascade, inverse: \SlideAttempt.parentPresentation)
    var standaloneSlideAttempts: [SlideAttempt] = []

    var latestFullAttempt: FullAttempt? {
        fullAttempts.sorted { $0.date > $1.date }.first
    }

    init(
        id: UUID = UUID(),
        title: String = "",
        keynotePath: String = "",
        firstSlide: Int = 1,
        lastSlide: Int = 1
    ) {
        self.id = id
        self.title = title
        self.keynotePath = keynotePath
        self.firstSlide = firstSlide
        self.lastSlide = lastSlide
        print("[\(Date())] [SessionModel] 🆕 Created PresentationSession -> ID: \(self.id), Title: '\(title)', Path: '\(keynotePath)'")
    }
    
    // MARK: - Debug Helper
    @MainActor
    static func debugLogAllSessions(in context: ModelContext, label: String) {
        let descriptor = FetchDescriptor<PresentationSession>(sortBy: [SortDescriptor(\.createdAt, order: .forward)])
        let sessions = (try? context.fetch(descriptor)) ?? []
        print("\n==================================================")
        print("🗄 [DEBUG DB: \(label)]")
        print("Total Presentations in DB: \(sessions.count)")
        for (index, s) in sessions.enumerated() {
            print("  [\(index + 1)] ID: \(s.id)")
            print("      Title: \(s.title)")
            print("      Path : \(s.keynotePath)")
        }
        print("==================================================\n")
    }
}

// MARK: - FullAttempt

@Model
final class FullAttempt: TranscriptProvider {
    var id: UUID = UUID()
    var date: Date = Date()
    var duration: TimeInterval = 0
    var transcript: String = ""
    var fillerCount: Int = 0
    var totalWords: Int = 0
    var highlightedSegmentsData: Data = Data()
    var fillerEventsData: Data = Data()
    var audioFileURL: URL?

    var presentation: PresentationSession?

    @Relationship(deleteRule: .cascade, inverse: \SlideAttempt.parentFullAttempt)
    var slideAttempts: [SlideAttempt] = []

    var highlightedSegments: [HighlightedSegment] {
        (try? JSONDecoder().decode([HighlightedSegment].self, from: highlightedSegmentsData)) ?? []
    }

    var fillerEvents: [FillerEvent] {
        (try? JSONDecoder().decode([FillerEvent].self, from: fillerEventsData)) ?? []
    }

    init(
        date: Date = Date(),
        duration: TimeInterval = 0,
        transcript: String = "",
        fillerCount: Int = 0,
        totalWords: Int = 0,
        highlightedSegments: [HighlightedSegment] = [],
        fillerEvents: [FillerEvent] = [],
        audioFileURL: URL? = nil
    ) {
        self.date = date
        self.duration = duration
        self.transcript = transcript
        self.fillerCount = fillerCount
        self.totalWords = totalWords
        self.highlightedSegmentsData = (try? JSONEncoder().encode(highlightedSegments)) ?? Data()
        self.fillerEventsData = (try? JSONEncoder().encode(fillerEvents)) ?? Data()
        self.audioFileURL = audioFileURL
        
        print("[\(Date())] [SessionModel] 🆕 Created FullAttempt -> ID: \(self.id)")
    }
}

// MARK: - SlideAttempt

@Model
final class SlideAttempt: TranscriptProvider {
    var id: UUID = UUID()
    var date: Date = Date()
    var slideNumber: Int = 1
    var duration: TimeInterval = 0
    var transcript: String = ""
    var fillerCount: Int = 0
    var totalWords: Int = 0
    var highlightedSegmentsData: Data = Data()
    var fillerEventsData: Data = Data()
    var audioFileURL: URL?

    var parentFullAttempt: FullAttempt?
    var parentPresentation: PresentationSession?

    var highlightedSegments: [HighlightedSegment] {
        (try? JSONDecoder().decode([HighlightedSegment].self, from: highlightedSegmentsData)) ?? []
    }

    var fillerEvents: [FillerEvent] {
        (try? JSONDecoder().decode([FillerEvent].self, from: fillerEventsData)) ?? []
    }

    init(
        slideNumber: Int = 1,
        date: Date = Date(),
        duration: TimeInterval = 0,
        transcript: String = "",
        fillerCount: Int = 0,
        totalWords: Int = 0,
        highlightedSegments: [HighlightedSegment] = [],
        fillerEvents: [FillerEvent] = [],
        audioFileURL: URL? = nil
    ) {
        self.slideNumber = slideNumber
        self.date = date
        self.duration = duration
        self.transcript = transcript
        self.fillerCount = fillerCount
        self.totalWords = totalWords
        self.highlightedSegmentsData = (try? JSONEncoder().encode(highlightedSegments)) ?? Data()
        self.fillerEventsData = (try? JSONEncoder().encode(fillerEvents)) ?? Data()
        self.audioFileURL = audioFileURL
        
        print("[\(Date())] [SessionModel] 🆕 Created SlideAttempt -> ID: \(self.id), Slide: \(slideNumber)")
    }
}

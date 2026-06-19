# SwiftData Migration — SpeechSession → PresentationSession

## Schema Lama

Satu flat model `SpeechSession` dengan `kind` string untuk membedakan master vs per-slide:

```swift
@Model final class SpeechSession {
    var kind: String        // "master" | "topic"
    var parentID: UUID?     // relasi manual ke master
    var topicIndex: Int?
    var slideNumber: Int?
    var keynotePath: String
    // ... dst
}
```

---

## Schema Baru

Tiga model dengan relasi SwiftData proper:

```swift
@Model final class PresentationSession { ... }  // container
@Model final class FullAttempt { ... }           // 1 kali full practice
@Model final class SlideAttempt { ... }          // 1 kali practice per-slide
```

---

## File: SessionModel.swift (Rewrite Penuh)

Hapus seluruh isi `SessionModel.swift`, ganti dengan ini:

```swift
import Foundation
import SwiftData

struct HighlightedSegment: Codable {
    let word: String
    let isFiller: Bool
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

    @Relationship(deleteRule: .cascade, inverse: \FullAttempt.presentation)
    var fullAttempts: [FullAttempt] = []

    @Relationship(deleteRule: .cascade, inverse: \SlideAttempt.parentPresentation)
    var standaloneSlideAttempts: [SlideAttempt] = []

    var latestFullAttempt: FullAttempt? {
        fullAttempts.sorted { $0.date > $1.date }.first
    }

    init(
        title: String = "",
        keynotePath: String = "",
        firstSlide: Int = 1,
        lastSlide: Int = 1
    ) {
        self.title = title
        self.keynotePath = keynotePath
        self.firstSlide = firstSlide
        self.lastSlide = lastSlide
    }
}

// MARK: - FullAttempt

@Model
final class FullAttempt {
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
    }
}

// MARK: - SlideAttempt

@Model
final class SlideAttempt {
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
    }
}
```

---

## File: App Entry Point — Ganti Schema

Cari bagian `.modelContainer(...)` di `PresentationCoachApp.swift`, ganti:

```swift
// SEBELUM
.modelContainer(for: SpeechSession.self)

// SESUDAH
.modelContainer(for: [
    PresentationSession.self,
    FullAttempt.self,
    SlideAttempt.self
])
```

Karena ini breaking schema change, tambahkan wipe store untuk dev di atas `.modelContainer`:

```swift
// Taruh ini sebelum .modelContainer di WindowGroup atau Scene
.onAppear {
    if !UserDefaults.standard.bool(forKey: "schema_v2") {
        // Hapus SwiftData store lama
        if let url = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("default.store") {
            try? FileManager.default.removeItem(at: url)
        }
        UserDefaults.standard.set(true, forKey: "schema_v2")
    }
}
```

Atau cara paling cepat saat dev: **delete app dari simulator → install ulang**.

---

## Mapping Properti Lama → Baru

| `SpeechSession` (lama) | Model Baru |
|---|---|
| `kind == "master"` | `FullAttempt` |
| `kind == "topic"` | `SlideAttempt` |
| `keynotePath` | `PresentationSession.keynotePath` |
| `title` | `PresentationSession.title` |
| `parentID` | `SlideAttempt.parentFullAttempt` (relasi proper) |
| `topicIndex` | Dihapus — sort by `date` |
| `slideNumber` | `SlideAttempt.slideNumber` |
| `duration`, `transcript`, `fillerCount`, `totalWords` | Sama, ada di `FullAttempt` dan `SlideAttempt` |
| `highlightedSegmentsData`, `fillerEventsData` | Sama persis di semua model |
| `audioFileURL` | Sama persis di semua model |

---

## Error yang Muncul Setelah Migrate (Fix Manual di UI)

Semua error di bawah adalah compile error biasa karena type `SpeechSession` hilang. Fix satu-satu:

| Error | Fix |
|---|---|
| `SpeechSession` not found | Ganti referensi ke `FullAttempt` atau `PresentationSession` sesuai konteks |
| `@Query var sessions: [SpeechSession]` | Ganti ke `@Query var presentations: [PresentationSession]` |
| `.kind == "master"` | Tidak perlu — `FullAttempt` sudah pasti master |
| `.parentID` | Ganti ke `.parentFullAttempt` |
| `configureForMasterSession(title:)` | Lihat perubahan di RecordingViewModel |

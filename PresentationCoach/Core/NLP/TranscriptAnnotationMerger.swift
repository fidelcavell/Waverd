import Foundation

struct TranscriptAnnotationMerger {
    func merge(
        textResult: FillerResult,
        wordSegments: [WordSegment],
        audioEvents: [FillerEvent]
    ) -> [HighlightedSegment] {
        print("DEBUG TranscriptAnnotationMerger: Merging \(textResult.highlighted.count) words, \(wordSegments.count) whisper segments, \(audioEvents.count) audio events.")
        let words = textResult.highlighted.map {
            HighlightedSegment(word: $0.word, isFiller: $0.isFiller)
        }

        let pauses = audioEvents.filter { $0.type == .pause }

        guard !words.isEmpty else {
            return pauses
                .sorted { $0.start < $1.start }
                .map { HighlightedSegment(word: $0.type.transcriptToken, isFiller: false) }
        }

        let alignedWords = align(words: words, with: wordSegments)
        guard !alignedWords.isEmpty else {
            if pauses.isEmpty { return words }
            return appendAudioTokens(to: words, audioEvents: pauses)
        }

        var merged: [HighlightedSegment] = []
        var pauseIndex = 0
        let sortedPauses = pauses.sorted { $0.start < $1.start }

        for (i, word) in alignedWords.enumerated() {
            // Insert pause tokens that occur before this word
            while pauseIndex < sortedPauses.count,
                  sortedPauses[pauseIndex].start <= word.start {
                if !merged.isEmpty {
                    appendAudioTokenIfNeeded(
                        sortedPauses[pauseIndex],
                        to: &merged,
                        nearbyWords: alignedWords
                    )
                }
                pauseIndex += 1
            }

            // Detect swallowed verbal fillers: if WhisperKit left a timing gap between
            // consecutive words that isn't covered by a detected silence event, it means
            // there was sound in that gap that WhisperKit dropped → likely "um", "eee", etc.
            if i > 0 {
                let prevEnd = alignedWords[i - 1].end
                let gap = word.start - prevEnd
                if gap > 0.4 && !isGapCoveredBySilence(start: prevEnd, end: word.start, audioEvents: audioEvents) {
                    print("DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [\(String(format: "%.2f", prevEnd))-\(String(format: "%.2f", word.start))]s (gap: \(String(format: "%.2f", gap))s)")
                    merged.append(HighlightedSegment(word: "[filler]", isFiller: true))
                }
            }

            merged.append(word.segment)
        }

        if alignedWords.count < words.count {
            merged.append(contentsOf: words.dropFirst(alignedWords.count))
        }

        // Do not append trailing pauses at the end of the transcript.

        return merged
    }

    private func align(
        words: [HighlightedSegment],
        with wordSegments: [WordSegment]
    ) -> [TimedHighlightedSegment] {
        zip(words, wordSegments).map { word, segment in
            TimedHighlightedSegment(
                segment: word,
                start: segment.start,
                end: segment.end
            )
        }
    }

    private func appendAudioTokens(
        to words: [HighlightedSegment],
        audioEvents: [FillerEvent]
    ) -> [HighlightedSegment] {
        words + audioEvents
            .sorted { $0.start < $1.start }
            .map { HighlightedSegment(word: $0.type.transcriptToken, isFiller: true) }
    }

    private func appendAudioTokenIfNeeded(
        _ event: FillerEvent,
        to merged: inout [HighlightedSegment],
        nearbyWords: [TimedHighlightedSegment]
    ) {
        guard !isDuplicatedByTextFiller(event, nearbyWords: nearbyWords) else { 
            print("DEBUG TranscriptAnnotationMerger: Pause at \(event.start) ignored (duplicated by text filler)")
            return 
        }

        let token = event.type.transcriptToken
        guard merged.last?.word != token else { return }

        print("DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.")
        merged.append(
            HighlightedSegment(
                word: token,
                isFiller: false
            )
        )
    }

    /// Checks whether a timing gap between two words is fully covered by silence.
    /// Instead of a simple overlap percentage, this subtracts all silence events from the gap
    /// and checks if any remaining "sound portion" exceeds 0.3s.
    /// This correctly handles cases like: [word_end ... pause ... "um" ... next_word_start]
    /// where the pause covers most of the gap but there's a small residual sound (the "um").
    private func isGapCoveredBySilence(start: TimeInterval, end: TimeInterval, audioEvents: [FillerEvent]) -> Bool {
        let gapDuration = end - start
        guard gapDuration > 0 else { return true }

        // Sort silence events that overlap with this gap
        let relevantSilences = audioEvents
            .filter { $0.end > start && $0.start < end }
            .sorted { $0.start < $1.start }

        // Walk through the gap, subtracting silence to find uncovered sound portions
        var cursor = start
        for silence in relevantSilences {
            let silenceStart = max(start, silence.start)
            if cursor < silenceStart {
                // Sound portion found before this silence
                let soundDuration = silenceStart - cursor
                if soundDuration > 0.3 {
                    print("DEBUG TranscriptAnnotationMerger: Sound portion [\(String(format: "%.2f", cursor))-\(String(format: "%.2f", silenceStart))]s = \(String(format: "%.2f", soundDuration))s (pre-silence)")
                    return false
                }
            }
            cursor = max(cursor, min(end, silence.end))
        }

        // Check trailing sound portion after the last silence
        if cursor < end {
            let soundDuration = end - cursor
            if soundDuration > 0.3 {
                print("DEBUG TranscriptAnnotationMerger: Sound portion [\(String(format: "%.2f", cursor))-\(String(format: "%.2f", end))]s = \(String(format: "%.2f", soundDuration))s (post-silence)")
                return false
            }
        }

        return true
    }

    private func isDuplicatedByTextFiller(
        _ event: FillerEvent,
        nearbyWords: [TimedHighlightedSegment]
    ) -> Bool {
        nearbyWords.contains { word in
            guard word.segment.isFiller else { return false }
            // Only cancel the pause if the filler genuinely overlaps with the pause window.
            // A filler spoken AFTER the pause ends (word.start >= event.end) must NOT cancel it.
            // We require the filler to start clearly before pause ends, and end clearly after pause starts.
            return word.start < (event.end - 0.3) && word.end > (event.start + 0.3)
        }
    }
}

private struct TimedHighlightedSegment {
    let segment: HighlightedSegment
    let start: TimeInterval
    let end: TimeInterval
}

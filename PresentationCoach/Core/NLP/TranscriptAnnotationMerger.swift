import Foundation

struct TranscriptAnnotationMerger {
    func merge(
        textResult: FillerResult,
        wordSegments: [WordSegment],
        audioEvents: [FillerEvent]
    ) -> [HighlightedSegment] {
        let words = textResult.highlighted.map {
            HighlightedSegment(word: $0.word, isFiller: $0.isFiller)
        }

        // Only pauses are stable enough to inject into the visible transcript.
        let annotatableAudioEvents = audioEvents.filter { $0.type == .pause }

        guard !annotatableAudioEvents.isEmpty else { return words }
        guard !words.isEmpty else {
            return annotatableAudioEvents
                .sorted { $0.start < $1.start }
                .map { HighlightedSegment(word: $0.type.transcriptToken, isFiller: true) }
        }

        let alignedWords = align(words: words, with: wordSegments)
        guard !alignedWords.isEmpty else {
            return appendAudioTokens(to: words, audioEvents: annotatableAudioEvents)
        }

        var merged: [HighlightedSegment] = []
        var eventIndex = 0
        let sortedEvents = annotatableAudioEvents.sorted { $0.start < $1.start }

        for word in alignedWords {
            while eventIndex < sortedEvents.count,
                  sortedEvents[eventIndex].start <= word.start {
                appendAudioTokenIfNeeded(
                    sortedEvents[eventIndex],
                    to: &merged,
                    nearbyWords: alignedWords
                )
                eventIndex += 1
            }

            merged.append(word.segment)
        }

        if alignedWords.count < words.count {
            merged.append(contentsOf: words.dropFirst(alignedWords.count))
        }

        while eventIndex < sortedEvents.count {
            appendAudioTokenIfNeeded(
                sortedEvents[eventIndex],
                to: &merged,
                nearbyWords: alignedWords
            )
            eventIndex += 1
        }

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
        guard !isDuplicatedByTextFiller(event, nearbyWords: nearbyWords) else { return }

        let token = event.type.transcriptToken
        guard merged.last?.word != token else { return }

        merged.append(
            HighlightedSegment(
                word: token,
                isFiller: true
            )
        )
    }

    private func isDuplicatedByTextFiller(
        _ event: FillerEvent,
        nearbyWords: [TimedHighlightedSegment]
    ) -> Bool {
        nearbyWords.contains { word in
            guard word.segment.isFiller else { return false }
            return word.end >= event.start - 0.15 && word.start <= event.end + 0.15
        }
    }
}

private struct TimedHighlightedSegment {
    let segment: HighlightedSegment
    let start: TimeInterval
    let end: TimeInterval
}

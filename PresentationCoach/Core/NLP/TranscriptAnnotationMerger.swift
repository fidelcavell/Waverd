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

        // Speaker-relative threshold for detecting fillers absorbed into a word's timestamp.
        // Uses 2.5× the speaker's own average s/char ratio, with a safe floor of 0.14.
        // E.g. fast speaker (avg 0.06 s/char) → threshold = 0.15; slow speaker (avg 0.12) → 0.30.
        let speakerAvgRatio = textResult.avgWordRatio
        let absorbedFillerRatioThreshold = max(0.14, speakerAvgRatio * 2.5)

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
                    // Count how many fillers were swallowed using audio-event separators.
                    //
                    // Strategy: find the end of the main pause within this gap — all filler
                    // sounds happen AFTER the pause ends. Then count shortSilence events in
                    // that post-pause window: each one marks a boundary between two distinct
                    // filler sounds (e.g. "um" → silence → "eee" = 1 separator = 2 fillers).
                    // This avoids fragile duration math and adapts to any speaking rate.
                    let pauseInGap = audioEvents
                        .filter { $0.type == .pause && $0.end > prevEnd && $0.start < word.start }
                        .max(by: { $0.end < $1.end })
                    let postPauseStart = pauseInGap.map { min($0.end, word.start) } ?? prevEnd

                    let separatorCount = audioEvents.filter {
                        $0.type == .shortSilence &&
                        $0.start >= postPauseStart &&
                        $0.end <= word.start
                    }.count
                    let fillerCount = max(1, min(3, separatorCount + 1))
                    print("DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [\(String(format: "%.2f", prevEnd))-\(String(format: "%.2f", word.start))]s (post-pause start: \(String(format: "%.2f", postPauseStart))s, separators: \(separatorCount) → \(fillerCount) filler(s))")
                    for _ in 0..<fillerCount {
                        merged.append(HighlightedSegment(word: "[filler]", isFiller: true))
                    }
                }
            }

            // Detect fillers absorbed into the NEXT word's Whisper timestamp.
            // When WhisperKit drops a short filler (e.g. "eee") immediately after an NLP-detected
            // filler word, it often compresses the gap to ~0s but inflates the following word's
            // duration (absorbing the filler sound into that word's timestamp window).
            // Heuristic: previous word is NLP filler + gap is near zero + current word has a
            // suspiciously high duration/char ratio (>0.20 s/char, vs. typical Indonesian ~0.06–0.09).
            if i > 0 {
                let prevWord = alignedWords[i - 1]
                let compressedGap = word.start - prevWord.end
                let wordDuration = word.end - word.start
                // Use only letter characters for an accurate char count
                let letterCount = Double(max(1, word.segment.word.filter { $0.isLetter }.count))
                let wordRatio = wordDuration / letterCount
                if prevWord.segment.isFiller
                    && !prevWord.segment.word.hasSuffix("...") // exclude stretched real words (e.g. "presentasi...")
                    && compressedGap <= 0.15        // near-zero gap — Whisper compressed (wider than 0.05 to absorb timing jitter)
                    && wordRatio > absorbedFillerRatioThreshold  // speaker-relative: word timing is inflated
                {
                    print("DEBUG TranscriptAnnotationMerger: Suspected absorbed filler before [\(word.segment.word)] (post-NLP-filler, ratio: \(String(format: "%.3f", wordRatio))s/char)")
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

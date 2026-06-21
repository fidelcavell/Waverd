import Foundation

struct TranscriptAnnotationMerger {

    // ── Hesitation sounds ────────────────────────────────────────────────────
    // These are non-word vocalizations. A [filler] token must NOT be injected
    // immediately after one of these — the hesitation IS already the filler event.
    // Real-word fillers ("tuh", "kan", "gitu" …) are NOT in this set, so a
    // swallowed filler detected after them is still eligible for injection.
    private static let hesitationSounds: Set<String> = [
        "e", "m", "eh", "em", "emm", "eee", "eeee", "eeeee",
        "ah", "ahh", "oh", "ohh", "um", "uhh", "hm", "hmm",
        "uh", "uhm", "umm",
    ]

    /// Returns true when the word is a non-word hesitation sound (including
    /// any all-same-char repetition of vowels/nasals like "eeeee", "hmmm").
    private func isHesitationFiller(_ word: String) -> Bool {
        let w = word
            .trimmingCharacters(in: .punctuationCharacters)
            .lowercased()
        if Self.hesitationSounds.contains(w) { return true }
        // Repetition sounds: single unique char from the hesitation set
        let chars = Set(w)
        let hesChars: Set<Character> = ["e", "a", "o", "u", "h", "m", "n"]
        return chars.count == 1 && !chars.isDisjoint(with: hesChars)
    }

    /// Returns true when adding a [filler] token RIGHT NOW would create a
    /// disallowed back-to-back filler sequence, given the current tail of `merged`.
    ///
    /// Disallowed predecessors:
    ///   • Another [filler] token                     → [filler][filler] bad
    ///   • A stretched word  ("presentasi...")        → stretch[filler] bad
    ///   • A hesitation-sound filler ("um", "eh" …)  → um[filler] bad
    ///
    /// Allowed predecessors:
    ///   • A real-word filler ("tuh", "kan", "gitu")  → kan[filler] ok
    ///   • Any normal (non-filler) word               → word[filler] ok
    private func wouldCreateConsecutiveFiller(merged: [HighlightedSegment]) -> Bool {
        guard let prev = merged.last else { return false }

        // Previous token is itself a [filler] injection
        if prev.word == "[filler]" { return true }

        if prev.isFiller {
            // Stretched word (e.g. "presentasi...")
            if prev.word.hasSuffix("...") { return true }
            // Hesitation sound filler (e.g. "um", "eee")
            if isHesitationFiller(prev.word) { return true }
        }

        return false
    }

    func merge(
        textResult: FillerResult,
        wordSegments: [WordSegment],
        audioEvents: [FillerEvent],
        secondPass: SecondPassResult = .empty
    ) -> [HighlightedSegment] {
        print("DEBUG TranscriptAnnotationMerger: Merging \(textResult.highlighted.count) words, \(wordSegments.count) whisper segments, \(audioEvents.count) audio events.")
        let words = textResult.highlighted.map {
            HighlightedSegment(word: $0.word, isFiller: $0.isFiller)
        }

        // Speaker-relative threshold for detecting fillers absorbed into a word's timestamp.
        let speakerAvgRatio = textResult.avgWordRatio
        let absorbedFillerRatioThreshold = max(0.14, speakerAvgRatio * 2.2)

        let pauses = audioEvents.filter { $0.type == .pause }

        guard !words.isEmpty else {
            return pauses
                .sorted { $0.start < $1.start }
                .map { HighlightedSegment(word: $0.type.transcriptToken, isFiller: false, start: $0.start, end: $0.end) }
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

            // ── Gap-Based Swallowed Filler Detection ─────────────────────────
            if i > 0 {
                let prevWord = alignedWords[i - 1]
                let prevEnd  = prevWord.end
                let gap      = word.start - prevEnd

                // Suppress if the previous word is a hesitation filler, a stretch,
                // or already a [filler] token. Real-word fillers ("tuh", "kan") are
                // allowed to be followed by a [filler].
                let prevBlocksGapFiller =
                    prevWord.segment.word == "[filler]"
                    || (prevWord.segment.isFiller && prevWord.segment.word.hasSuffix("..."))
                    || (prevWord.segment.isFiller && isHesitationFiller(prevWord.segment.word))

                if gap > 0.4 && !prevBlocksGapFiller && !wouldCreateConsecutiveFiller(merged: merged) {

                    // ── Second-pass VAD decision ─────────────────────────────
                    let hasConfirmed = secondPass.confirmedFillers.contains {
                        $0.start < word.start && $0.end > prevEnd
                    }
                    let wasAnalyzed = secondPass.analyzedRanges.contains {
                        $0.start < word.start && $0.end > prevEnd
                    }

                    if hasConfirmed {
                        // Second-pass VAD found non-lexical audio in this gap → inject.
                        // We still honour any pause event inside the gap to push the
                        // filler token to the right start position.
                        let pauseInGap = audioEvents
                            .filter { $0.type == .pause && $0.end > prevEnd && $0.start < word.start }
                            .max(by: { $0.end < $1.end })
                        let postPauseStart = pauseInGap.map { min($0.end, word.start) } ?? prevEnd
                        print("DEBUG TranscriptAnnotationMerger: ✅ 2nd-pass confirmed filler in gap [\(String(format: "%.2f", prevEnd))–\(String(format: "%.2f", word.start))]s")
                        merged.append(HighlightedSegment(word: "[filler]", isFiller: true, start: postPauseStart, end: word.start))

                    } else if !wasAnalyzed
                        && !isGapCoveredBySilence(start: prevEnd, end: word.start, audioEvents: audioEvents)
                    {
                        // No second-pass data for this gap → fall back to timing heuristic.
                        let pauseInGap = audioEvents
                            .filter { $0.type == .pause && $0.end > prevEnd && $0.start < word.start }
                            .max(by: { $0.end < $1.end })
                        let postPauseStart = pauseInGap.map { min($0.end, word.start) } ?? prevEnd
                        let separatorCount = audioEvents.filter {
                            $0.type == .shortSilence && $0.start >= postPauseStart && $0.end <= word.start
                        }.count
                        print("DEBUG TranscriptAnnotationMerger: Heuristic filler in gap [\(String(format: "%.2f", prevEnd))–\(String(format: "%.2f", word.start))]s (no 2nd-pass data, separators: \(separatorCount))")
                        merged.append(HighlightedSegment(word: "[filler]", isFiller: true, start: postPauseStart, end: word.start))

                    } else if wasAnalyzed && !hasConfirmed {
                        // Second-pass analysed and REJECTED this gap → suppress heuristic.
                        print("DEBUG TranscriptAnnotationMerger: ❌ 2nd-pass rejected gap [\(String(format: "%.2f", prevEnd))–\(String(format: "%.2f", word.start))]s — no filler injected.")
                    }
                }
            }

            // ── Absorbed-Filler Detection (next-word timestamp inflation) ─────
            // Only fires when the preceding word is a REAL-WORD filler (e.g. "tuh",
            // "kan"). Hesitation sounds like "um" are already the filler; injecting
            // another [filler] after them would double-count.
            if i > 0 {
                let prevWord = alignedWords[i - 1]
                let compressedGap = word.start - prevWord.end
                let wordDuration = word.end - word.start
                let letters = word.segment.word.filter { $0.isLetter }.count
                let letterCount = Double(max(1, letters))
                let wordRatio = wordDuration / letterCount

                let prevIsRealWordFiller = prevWord.segment.isFiller
                    && !prevWord.segment.word.hasSuffix("...")
                    && !isHesitationFiller(prevWord.segment.word)
                    && prevWord.segment.word != "[filler]"

                if prevIsRealWordFiller
                    && compressedGap <= 0.15
                    && letters > 1
                    && wordRatio > absorbedFillerRatioThreshold
                    && !wouldCreateConsecutiveFiller(merged: merged)
                {
                    print("DEBUG TranscriptAnnotationMerger: Suspected absorbed filler before [\(word.segment.word)] (post-real-word-filler, ratio: \(String(format: "%.3f", wordRatio))s/char)")
                    merged.append(HighlightedSegment(word: "[filler]", isFiller: true, start: word.start, end: word.start))
                }
            }

            // ── Redistribution target (FIX 1) ────────────────────────────────
            // FillerWordDetector detected that a filler was absorbed into THIS
            // word's Whisper timestamp. Inject [filler] immediately before it,
            // but only if this wouldn't produce a back-to-back filler sequence.
            if textResult.redistributionFillerIndices.contains(i),
               !wouldCreateConsecutiveFiller(merged: merged)
            {
                print("DEBUG TranscriptAnnotationMerger: Injecting [filler] before [\(word.segment.word)] (Duration Redistribution target at index \(i))")
                merged.append(HighlightedSegment(word: "[filler]", isFiller: true, start: word.start, end: word.start))
            }

            // Append the word itself
            merged.append(
                HighlightedSegment(
                    word: word.segment.word,
                    isFiller: word.segment.isFiller,
                    start: word.start,
                    end: word.end
                )
            )

            // NOTE: We intentionally do NOT inject a trailing [filler] after
            // every stretched word ("presentasi..."). The stretch suffix already
            // communicates the hesitation; a second [filler] token would be
            // redundant and violates the consecutive-filler rule.
        }

        if alignedWords.count < words.count {
            merged.append(contentsOf: words.dropFirst(alignedWords.count))
        }

        // MARK: - FIX 4
        // Trailing-gap filler detection.
        //
        // When a filler occurs at the very END of a recording (e.g. "ya... um."),
        // Whisper may transcribe "ya..." as the last word but drop the trailing "um".
        // No inter-word gap exists after the last word, so the existing gap-loop
        // never fires. We handle this with a dedicated trailing check.
        //
        // Conditions:
        //   1. Last aligned word ends at `lastEnd`.
        //   2. There is recorded audio after `lastEnd` (approximated from the last
        //      audio event's end time or the end of the last silence window).
        //   3. The trailing window is not fully covered by silence.
        //   4. The trailing window is long enough to contain a filler (> 0.3s of sound).
        //   5. The last segment in `merged` is not already a filler token/stretch.
        if let lastAligned = alignedWords.last,
           !wouldCreateConsecutiveFiller(merged: merged)
        {
            let lastEnd = lastAligned.end
            // Approximate the recording end from the latest audio event timestamp.
            let recordingEnd = audioEvents.map { $0.end }.max() ?? lastEnd
            let trailingGap = recordingEnd - lastEnd

            // Check if the last word itself was a massive stretch that likely absorbed the trailing filler.
            let lastWordDuration = lastAligned.end - lastAligned.start
            let letterCount = lastAligned.segment.word.filter { $0.isLetter }.count
            let lastWordChars = Double(max(1, letterCount))
            let isLastWordAbsorbedStretch = letterCount > 1 && (lastWordDuration / lastWordChars) > absorbedFillerRatioThreshold

            if (trailingGap > 0.3 && !isGapCoveredBySilence(start: lastEnd, end: recordingEnd, audioEvents: audioEvents)) || isLastWordAbsorbedStretch {
                print("DEBUG TranscriptAnnotationMerger: Trailing sound or absorbed stretch detected → injecting trailing [filler]")
                merged.append(HighlightedSegment(word: "[filler]", isFiller: true, start: lastEnd, end: recordingEnd))
            }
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
            .map { HighlightedSegment(word: $0.type.transcriptToken, isFiller: true, start: $0.start, end: $0.end) }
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
                isFiller: false,
                start: event.start,
                end: event.end
            )
        )
    }

    /// Returns true if the gap is fully covered by silence (no residual sound > 0.4s).
    ///
    /// MARK: - FIX 5b
    /// Raised the "residual sound" threshold from 0.3s to 0.4s.
    ///
    /// At 0.3s, a gap like "oke [end=1.08] → jadi [start=1.52]" = 0.44s with no
    /// silence events would fire (0.44s > 0.3s), injecting a spurious [filler]
    /// between a normal word and the next. Indonesian speakers routinely have
    /// 0.3–0.4s micro-pauses between words at the start of a sentence.
    ///
    /// At 0.4s, only genuine filler sounds (typically 0.4–0.8s) trigger injection.
    /// A gap of 0.44s with the full 0.44s as uncovered sound is right at the edge —
    /// which is intentional: the gap threshold (> 0.4s) plus sound threshold (> 0.4s)
    /// together require that MOST of the gap be sound, not just the tail end of it.
    private func isGapCoveredBySilence(start: TimeInterval, end: TimeInterval, audioEvents: [FillerEvent]) -> Bool {
        let gapDuration = end - start
        guard gapDuration > 0 else { return true }

        let relevantSilences = audioEvents
            .filter { $0.end > start && $0.start < end }
            .sorted { $0.start < $1.start }

        // MARK: - FIX 5b (cont.) — threshold raised to 0.4s
        let soundPortionThreshold: TimeInterval = 0.4

        var cursor = start
        for silence in relevantSilences {
            let silenceStart = max(start, silence.start)
            if cursor < silenceStart {
                let soundDuration = silenceStart - cursor
                if soundDuration > soundPortionThreshold {
                    print("DEBUG TranscriptAnnotationMerger: Sound portion [\(String(format: "%.2f", cursor))-\(String(format: "%.2f", silenceStart))]s = \(String(format: "%.2f", soundDuration))s (pre-silence)")
                    return false
                }
            }
            cursor = max(cursor, min(end, silence.end))
        }

        if cursor < end {
            let soundDuration = end - cursor
            if soundDuration > soundPortionThreshold {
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
            return word.start < (event.end - 0.3) && word.end > (event.start + 0.3)
        }
    }
}

private struct TimedHighlightedSegment {
    let segment: HighlightedSegment
    let start: TimeInterval
    let end: TimeInterval
}

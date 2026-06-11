import Foundation
import NaturalLanguage

struct FillerResult {
    let fillerCount: Int
    let totalWords: Int
    let highlighted: [(word: String, isFiller: Bool)]
    /// The speaker's average seconds-per-character ratio for normally spoken words.
    let avgWordRatio: Double

    // MARK: - FIX 1
    // Indices into `highlighted` where a [filler] must be injected BEFORE the
    // word by TranscriptAnnotationMerger. These are words whose Whisper timestamps
    // were inflated by an absorbed filler from the previous word, detected via
    // the Duration Redistribution heuristic.
    //
    // Key contract: words at these indices are normal content words rendered as-is.
    // The "..." suffix is NOT applied to them. The merger is responsible for
    // prepending the [filler] token.
    let redistributionFillerIndices: Set<Int>
}

struct FillerWordDetector {
    static let defaultFillers: Set<String> = [
        // MARK: - Hesitation sounds
        "e", "m", "eh", "em", "emm", "eee", "eeee", "eeeee",
        "ah", "ahh", "oh", "ohh", "um", "uhh", "hm", "hmm",
        // MARK: - Core Indonesian fillers
        "anu", "gitu", "gini", "kan", "dong", "deh", "sih",
        "loh", "lho", "nah", "nih", "tuh", "yah", "ya",
        // MARK: - Soft discourse markers
        "kayak", "kaya", "soalnya", "sebenernya", "sebenarnya",
    ]
    
    private let fillerSet: Set<String>
    private let fillerPhrases: [String]
    
    init() {
        if let url = Bundle.main.url(forResource: "FillerWords", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([String].self, from: data) {
            let normalized = list.map {
                $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            }.filter { !$0.isEmpty }
            fillerSet = Set(normalized.filter { !$0.contains(" ") })
            fillerPhrases = normalized.filter { $0.contains(" ") }
        } else {
            fillerSet = Self.defaultFillers
            fillerPhrases = [
                "ya kan", "gitu kan", "gimana ya", "kayak gitu",
                "maksud saya", "maksud aku", "dalam artian", "dengan kata lain",
                "kurang lebih", "kira kira",
            ]
        }
    }
    
    func analyze(_ text: String, wordSegments: [WordSegment] = [], audioEvents: [FillerEvent] = []) -> FillerResult {
        // ── Baseline calculation ──────────────────────────────────────────────
        var stretchThresholdRatio: Double = 0.15
        var avgRatio: Double = 0.08
        if !wordSegments.isEmpty {
            let trimSet = CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines)
            let validSegments = wordSegments.filter { $0.word.trimmingCharacters(in: trimSet).count > 0 }
            if !validSegments.isEmpty {
                let pauseEvents = audioEvents.filter { $0.type == .pause }
                let proximityForBaseline: Double = 1.5
                let cleanSegments = validSegments.filter { seg in
                    !pauseEvents.contains { pause in
                        abs(pause.start - seg.end) < proximityForBaseline ||
                        abs(pause.end - seg.start) < proximityForBaseline ||
                        (min(seg.end, pause.end) - max(seg.start, pause.start)) > 0
                    }
                }
                let baseSegments = cleanSegments.isEmpty ? validSegments : cleanSegments
                let ratios = baseSegments.map { ($0.end - $0.start) / Double($0.word.trimmingCharacters(in: trimSet).count) }
                let avg = ratios.reduce(0, +) / Double(ratios.count)
                let variance = ratios.map { pow($0 - avg, 2) }.reduce(0, +) / Double(ratios.count)
                let stdDev = sqrt(variance)
                avgRatio = avg
                stretchThresholdRatio = max(0.12, min(avg + (2.0 * stdDev), 0.4))
            }
        }

        // ── PASS 1: Collect per-token acoustic results ────────────────────────
        // We pre-scan all tokens against Whisper segments so that redistribution
        // detection (which looks at token[i] AND segment[i+1]) can correctly tag
        // the NEXT token's index rather than the current one.
        let trimSet = CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines)
        var tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text

        // Collect all tokens first
        var rawTokens: [(word: String, raw: String)] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let tokenWord = String(text[range]).lowercased()
            let rawToken = String(text[range])
            rawTokens.append((word: tokenWord, raw: rawToken))
            return true
        }

        // MARK: - FIX 1
        // Align each NLP token with its Whisper segment and evaluate all
        // acoustic checks in one pass, building an index set for redistribution targets.
        var segmentIndex = 0
        // For each NLP token index, store the matched Whisper segment index (or nil).
        var tokenSegmentMap: [Int: Int] = [:]
        for (tokenIdx, token) in rawTokens.enumerated() {
            let cleanToken = token.word.trimmingCharacters(in: trimSet)
            guard !cleanToken.isEmpty else { continue }
            let lookaheadLimit = min(segmentIndex + 3, wordSegments.count)
            for i in segmentIndex..<lookaheadLimit {
                let seg = wordSegments[i]
                let cleanWhisper = seg.word.lowercased().trimmingCharacters(in: trimSet)
                let isMatch = cleanWhisper == cleanToken ||
                              (cleanWhisper.count >= 4 && cleanToken.count >= 4 &&
                               (cleanWhisper.hasPrefix(cleanToken) || cleanToken.hasPrefix(cleanWhisper)))
                if isMatch {
                    tokenSegmentMap[tokenIdx] = i
                    segmentIndex = i + 1
                    break
                }
            }
        }

        // Now evaluate acoustic stretch for each mapped token, and detect
        // redistribution targets (the NEXT token gets the filler injection flag).
        var redistributionFillerIndices: Set<Int> = []
        var directStretchIndices: Set<Int> = []

        for (tokenIdx, token) in rawTokens.enumerated() {
            guard let segIdx = tokenSegmentMap[tokenIdx] else { continue }
            let segment = wordSegments[segIdx]
            let cleanToken = token.word.trimmingCharacters(in: trimSet)
            let cleanWhisper = segment.word.lowercased().trimmingCharacters(in: trimSet)
            let duration = segment.end - segment.start
            let charCount = Double(max(1, cleanWhisper.count))
            let ratio = duration / charCount

            // MARK: - FIX 2
            // Removed cleanWhisper.count >= 4 guard from acoustic stretch.
            // Short words (e.g. "ya" 2 chars, "oke" 3 chars) with genuinely long
            // durations are real stretches and must not be blocked by a char-count gate.
            var isStretched = duration >= 0.6 && ratio >= stretchThresholdRatio

            if isStretched {
                let proximityThreshold: Double = 0.8
                let absorptionDetected = audioEvents.contains { silence in
                    let overlap = min(segment.end, silence.end) - max(segment.start, silence.start)
                    if silence.type == .pause {
                        let nearEnd = abs(silence.start - segment.end) < proximityThreshold
                        let nearStart = abs(silence.end - segment.start) < proximityThreshold
                        return nearEnd || nearStart || overlap > 0
                    } else {
                        return overlap > 0.2
                    }
                }
                if absorptionDetected {
                    print("DEBUG AcousticStretch: Ignored [\(cleanToken)] due to adjacent silence (Whisper timestamp bug).")
                    isStretched = false
                }
            }

            if isStretched {
                directStretchIndices.insert(tokenIdx)
                print("DEBUG AcousticStretch: [\(cleanToken)] dur=\(String(format: "%.2f", duration))s, chars=\(Int(charCount)), ratio=\(String(format: "%.3f", ratio)) (threshold=\(String(format: "%.3f", stretchThresholdRatio))) -> STRETCHED")
                continue  // direct stretch found, no redistribution check needed
            }

            // Duration Redistribution check: look ahead one Whisper segment.
            let nextSegIdx = segIdx + 1
            guard nextSegIdx < wordSegments.count else { continue }
            let nextSegment = wordSegments[nextSegIdx]
            let nextDuration = nextSegment.end - nextSegment.start
            let nextWord = nextSegment.word.trimmingCharacters(in: trimSet)
            let nextCharCount = Double(max(1, nextWord.count))
            let nextRatio = nextDuration / nextCharCount
            let gapToNext = nextSegment.start - segment.end

            let stretchableVowels: Set<Character> = ["a", "e", "i", "o", "u"]
            let endsWithStretchable = cleanToken.last.map { stretchableVowels.contains($0) } ?? false

            let proximityThreshold: Double = 0.8
            let nextNearSilence = audioEvents.contains { silence in
                let nearEnd = abs(silence.start - nextSegment.end) < proximityThreshold
                let nearStart = abs(silence.end - nextSegment.start) < proximityThreshold
                let overlaps = min(nextSegment.end, silence.end) - max(nextSegment.start, silence.start) > 0
                return nearEnd || nearStart || overlaps
            }

            // MARK: - FIX 3
            // Raised multiplier from 1.5× to 2.5×.
            //
            // At 1.5×, normal words that run slightly long (e.g. "melihat" at
            // 0.14 s/char vs avgRatio ~0.08) triggered false redistribution on
            // their predecessors ("perlu...", "hasil...") in Scenario 2.
            //
            // At 2.5×, the next word must be genuinely anomalous. Only words
            // whose Whisper timestamps were bulk-inflated by an absorbed filler
            // (e.g. "rencana" at ~1.0 s/char) will pass.
            let redistributionMultiplier: Double = 2.5

            if gapToNext < 0.15
                && nextRatio > (avgRatio * redistributionMultiplier)
                && nextNearSilence
                && endsWithStretchable
            {
                let expectedNextDuration = max(0.5, nextCharCount * avgRatio)
                let stolenDuration = max(0, nextDuration - expectedNextDuration)
                let redistributedDuration = duration + stolenDuration
                let redistributedRatio = redistributedDuration / max(1.0, charCount)

                if redistributedDuration >= 0.7 && redistributedRatio >= (stretchThresholdRatio * 0.9) {
                    print("DEBUG AcousticStretch: Duration Redistribution: '\(cleanToken)' actual=\(String(format: "%.2f", duration))s + stolen=\(String(format: "%.2f", stolenDuration))s from '\(nextWord)' → total=\(String(format: "%.2f", redistributedDuration))s, ratio=\(String(format: "%.3f", redistributedRatio)) (threshold=\(String(format: "%.3f", stretchThresholdRatio))) → Redistribution filler before '\(nextWord)'")

                    // MARK: - FIX 1 (core)
                    // Find the NLP token index that corresponds to the NEXT Whisper segment.
                    // That token should receive the [filler] injection BEFORE itself.
                    // The current token (cleanToken) is NOT marked as a stretch.
                    if let nextTokenIdx = tokenSegmentMap.first(where: { $0.value == nextSegIdx })?.key {
                        redistributionFillerIndices.insert(nextTokenIdx)
                    }
                }
            }
        }

        // ── PASS 2: Build final highlighted array ─────────────────────────────
        segmentIndex = 0
        var words: [String] = []
        var isFillers: [Bool] = []

        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let tokenIdx = words.count
            let tokenWord = String(text[range]).lowercased()
            let rawToken = String(text[range])

            let isDictFiller = fillerSet.contains(tokenWord)
            let isRepetition = isRepetitionSound(tokenWord)
            let isTextStretch = isStretchedWord(rawToken)
            let isDirectStretch = directStretchIndices.contains(tokenIdx)
            // Redistribution targets are NOT fillers themselves — they are normal words.
            // The merger will inject [filler] before them.
            let isRedistributionTarget = redistributionFillerIndices.contains(tokenIdx)

            let isFiller = isDictFiller || isRepetition || isTextStretch || isDirectStretch
            // Note: isRedistributionTarget does NOT contribute to isFiller here.

            var displayWord = tokenWord
            // Apply "..." only for direct stretches, never for redistribution targets.
            if (isTextStretch || isDirectStretch) && !isRedistributionTarget {
                displayWord += "..."
            }

            words.append(displayWord)
            isFillers.append(isFiller)
            return true
        }

        let phraseHits = phraseCount(in: text)
        let fillerCount = isFillers.filter { $0 }.count + phraseHits
        let highlighted = zip(words, isFillers).map { (word: $0.0, isFiller: $0.1) }

        return FillerResult(
            fillerCount: fillerCount,
            totalWords: words.count,
            highlighted: highlighted,
            avgWordRatio: avgRatio,
            redistributionFillerIndices: redistributionFillerIndices
        )
    }
    
    // MARK: - Helpers
    
    private func rawTokenWithTrailingPunctuation(
        text: String,
        tokenRange: Range<String.Index>,
        tokenWord: String
    ) -> String {
        var end = tokenRange.upperBound
        while end < text.endIndex {
            let ch = text[end]
            guard ch.unicodeScalars.allSatisfy({ CharacterSet.punctuationCharacters.contains($0) })
                    || ch == "…" || ch == "." else { break }
            end = text.index(after: end)
        }
        return String(text[tokenRange.lowerBound..<end]).lowercased()
    }
    
    private func isRepetitionSound(_ word: String) -> Bool {
        guard word.count >= 2 else { return false }
        let chars = Set(word)
        let hesitationChars: Set<Character> = ["e", "a", "o", "u", "h", "m", "n"]
        return chars.count == 1 && !chars.isDisjoint(with: hesitationChars)
    }
    
    /// MARK: - FIX 2
    /// Ellipsis suffix is now accepted on words of any length (≥ 1 letter).
    /// Previously "ya..." was blocked because its stripped form had < 4 chars.
    private func isStretchedWord(_ rawToken: String) -> Bool {
        if rawToken.hasSuffix("...") || rawToken.hasSuffix("…") {
            let stripped = rawToken.trimmingCharacters(in: .punctuationCharacters)
            return stripped.count >= 1  // any real letter before the dots
        }
        let stripped = rawToken.trimmingCharacters(in: .punctuationCharacters)
        guard stripped.count >= 3 else { return false }
        let chars = Array(stripped)
        let last = chars.last!
        var trailingCount = 0
        for ch in chars.reversed() {
            guard ch == last else { break }
            trailingCount += 1
        }
        let isPureRepetition = Set(chars).count == 1
        return trailingCount >= 3 && !isPureRepetition
    }
    
    private func phraseCount(in text: String) -> Int {
        let lowercased = text.lowercased()
        return fillerPhrases.reduce(0) { count, phrase in
            count + lowercased.components(separatedBy: phrase).count - 1
        }
    }
}

import Foundation
import NaturalLanguage

struct FillerResult {
    let fillerCount: Int
    let totalWords: Int
    let highlighted: [(word: String, isFiller: Bool)]
    /// The speaker's average seconds-per-character ratio for normally spoken words.
    /// Computed from Whisper word segments, excluding pause-adjacent words whose
    /// timestamps are distorted by silence absorption. Used by the merger to
    /// derive speaker-relative thresholds instead of hardcoded absolute values.
    let avgWordRatio: Double
}

struct FillerWordDetector {
    static let defaultFillers: Set<String> = [
        // MARK: - Hesitation sounds
        "e",
        "m",
        "eh",
        "em",
        "emm",
        "eee",
        "eeee",
        "eeeee",
        "ah",
        "ahh",
        "oh",
        "ohh",
        "um",
        "uhh",
        "hm",
        "hmm",
        
        // MARK: - Core Indonesian fillers
        "anu",
        "gitu",
        "gini",
        "kan",
        "dong",
        "deh",
        "sih",
        "loh",
        "lho",
        "nah",
        "nih",
        "tuh",
        "yah",
        "ya",
        
        // MARK: - Soft discourse markers
        "kayak",
        "kaya",
        "soalnya",
        "sebenernya",
        "sebenarnya",
    ]
    
    private let fillerSet: Set<String>
    private let fillerPhrases: [String]
    
    init() {
        if let url = Bundle.main.url(forResource: "FillerWords", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([String].self, from: data) {
            
            let normalized = list
                .map {
                    $0.lowercased()
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }
                .filter { !$0.isEmpty }
            
            fillerSet = Set(
                normalized.filter { !$0.contains(" ") }
            )
            
            fillerPhrases = normalized.filter {
                $0.contains(" ")
            }
        } else {
            
            fillerSet = Self.defaultFillers
            
            fillerPhrases = [
                // MARK: - Conversational phrase fillers
                "ya kan",
                "gitu kan",
                "gimana ya",
                "kayak gitu",
                
                // MARK: - Clarification / restructuring phrases
                "maksud saya",
                "maksud aku",
                "dalam artian",
                "dengan kata lain",
                
                // MARK: - Approximation phrases
                "kurang lebih",
                "kira kira",
            ]
        }
    }
    
    func analyze(_ text: String, wordSegments: [WordSegment] = [], audioEvents: [FillerEvent] = []) -> FillerResult {
        // Calculate dynamic baseline for acoustic stretching
        var stretchThresholdRatio: Double = 0.15
        var avgRatio: Double = 0.08
        if !wordSegments.isEmpty {
            let trimSet = CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines)
            let validSegments = wordSegments.filter { $0.word.trimmingCharacters(in: trimSet).count > 0 }
            if !validSegments.isEmpty {
                // Exclude segments adjacent to pause events — their Whisper timestamps are
                // inflated by silence absorption and would skew the baseline upward.
                let pauseEvents = audioEvents.filter { $0.type == .pause }
                let proximityForBaseline: Double = 1.5
                let cleanSegments = validSegments.filter { seg in
                    !pauseEvents.contains { pause in
                        abs(pause.start - seg.end) < proximityForBaseline ||
                        abs(pause.end - seg.start) < proximityForBaseline ||
                        (min(seg.end, pause.end) - max(seg.start, pause.start)) > 0
                    }
                }
                // Fall back to all valid segments if filtering removed everything
                let baseSegments = cleanSegments.isEmpty ? validSegments : cleanSegments
                let ratios = baseSegments.map { ($0.end - $0.start) / Double($0.word.trimmingCharacters(in: trimSet).count) }
                let avg = ratios.reduce(0, +) / Double(ratios.count)
                let variance = ratios.map { pow($0 - avg, 2) }.reduce(0, +) / Double(ratios.count)
                let stdDev = sqrt(variance)
                avgRatio = avg
                stretchThresholdRatio = max(0.12, min(avg + (2.0 * stdDev), 0.4))
            }
        }
        
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        
        var words: [String] = []
        var isFillers: [Bool] = []
        var tokenIndex = 0
        var segmentIndex = 0
        
        // We enumerate over the raw text so we can inspect punctuation
        // attached to tokens (e.g. "maybe..." where "..." is part of the token).
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let tokenWord = String(text[range]).lowercased()
            let rawToken = String(text[range])
            
            let isDictFiller = fillerSet.contains(tokenWord)
            let isRepetition = isRepetitionSound(tokenWord)
            let isTextStretch = isStretchedWord(rawToken)
            let isAcousticStretch = isAcousticallyStretched(
                segmentIndex: &segmentIndex,
                wordSegments: wordSegments,
                audioEvents: audioEvents,
                tokenWord: tokenWord,
                stretchThresholdRatio: stretchThresholdRatio,
                avgRatio: avgRatio
            )
            
            let isFiller = isDictFiller || isRepetition || isTextStretch || isAcousticStretch
            
            var displayWord = tokenWord
            if isTextStretch || isAcousticStretch {
                displayWord += "..."
            }
            
            words.append(displayWord)
            isFillers.append(isFiller)
            
            tokenIndex += 1
            return true
        }
        
        let phraseHits = phraseCount(in: text)
        let fillerCount = isFillers.filter { $0 }.count + phraseHits
        let highlighted = zip(words, isFillers).map { (word: $0.0, isFiller: $0.1) }
        
        return FillerResult(
            fillerCount: fillerCount,
            totalWords: words.count,
            highlighted: highlighted,
            avgWordRatio: avgRatio
        )
    }
    
    // MARK: - Helpers
    
    /// Widens a tokenizer range to include any punctuation characters that
    /// immediately follow the token in the original string.
    /// This lets us see "maybe..." as a single raw token.
    private func rawTokenWithTrailingPunctuation(
        text: String,
        tokenRange: Range<String.Index>,
        tokenWord: String
    ) -> String {
        var end = tokenRange.upperBound
        while end < text.endIndex {
            let ch = text[end]
            // Include dots, ellipsis character, and other punctuation
            guard ch.unicodeScalars.allSatisfy({ CharacterSet.punctuationCharacters.contains($0) })
                    || ch == "…" || ch == "." else { break }
            end = text.index(after: end)
        }
        return String(text[tokenRange.lowerBound..<end]).lowercased()
    }
    
    /// Detects words that are a single repeated character (e.g. "eeeee", "ahhhh").
    /// WhisperKit transcribes elongated hesitation sounds literally, so we catch them here.
    private func isRepetitionSound(_ word: String) -> Bool {
        guard word.count >= 2 else { return false }
        let chars = Set(word)
        // Single repeated vowel or common hesitation consonant
        let hesitationChars: Set<Character> = ["e", "a", "o", "u", "h", "m", "n"]
        return chars.count == 1 && !chars.isDisjoint(with: hesitationChars)
    }
    
    /// Detects stretched/elongated words — real words where the speaker dragged
    /// out the ending, which WhisperKit transcribes as either repeated trailing
    /// characters ("maybeeee") or a trailing ellipsis ("maybe..." / "maybe…").
    ///
    /// Examples caught:
    ///   - "maybeeee"  → 3 trailing 'e' on a real word
    ///   - "maybe..."  → trailing ASCII ellipsis
    ///   - "maybe…"    → trailing Unicode ellipsis (U+2026)
    ///   - "sooo"      → 2 trailing 'o'
    ///
    /// Examples NOT caught (handled elsewhere):
    ///   - "eeeee"     → pure repetition sound → isRepetitionSound
    ///   - "maybe"     → normal word, no elongation signal
    private func isStretchedWord(_ rawToken: String) -> Bool {
        // 1. Ellipsis suffix is an unambiguous stretch signal from WhisperKit.
        if rawToken.hasSuffix("...") || rawToken.hasSuffix("…") {
            // Make sure there's an actual word before the dots (length > 0 after strip).
            let stripped = rawToken.trimmingCharacters(in: .punctuationCharacters)
            return stripped.count >= 2
        }
        
        // 2. Repeated trailing character on a word that isn't pure repetition.
        let stripped = rawToken.trimmingCharacters(in: .punctuationCharacters)
        guard stripped.count >= 3 else { return false }
        
        let chars = Array(stripped)
        let last = chars.last!
        
        // Count identical trailing characters.
        var trailingCount = 0
        for ch in chars.reversed() {
            guard ch == last else { break }
            trailingCount += 1
        }
        
        // Must have 3+ repeated trailing chars, but must NOT be a pure-repetition
        // sound (those are handled by isRepetitionSound).
        let isPureRepetition = Set(chars).count == 1
        return trailingCount >= 3 && !isPureRepetition
    }
    
    private func isAcousticallyStretched(
        segmentIndex: inout Int,
        wordSegments: [WordSegment],
        audioEvents: [FillerEvent],
        tokenWord: String,
        stretchThresholdRatio: Double,
        avgRatio: Double
    ) -> Bool {
        let trimSet = CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines)
        let cleanToken = tokenWord.lowercased().trimmingCharacters(in: trimSet)
        guard !cleanToken.isEmpty else { return false }
        
        // Lookahead window: allow up to 3 segments ahead to find a match,
        // so a single misaligned word doesn't permanently ruin synchronization.
        let lookaheadLimit = min(segmentIndex + 3, wordSegments.count)
        
        for i in segmentIndex..<lookaheadLimit {
            let segment = wordSegments[i]
            let cleanWhisper = segment.word.lowercased().trimmingCharacters(in: trimSet)
            
            // Robust matching: exact match, or substring match if the word is long enough
            let isMatch = cleanWhisper == cleanToken ||
                          (cleanWhisper.count >= 4 && cleanToken.count >= 4 &&
                          (cleanWhisper.hasPrefix(cleanToken) || cleanToken.hasPrefix(cleanWhisper)))
            
            if isMatch {
                // Match found! Sync the pointer to the NEXT item for future tokens
                segmentIndex = i + 1
                
                let duration = segment.end - segment.start
                let charCount = Double(max(1, cleanWhisper.count))
                let ratio = duration / charCount
                
                // Dynamic baseline thresholding (fixes magic numbers)
                // Use 0.6s minimum (down from 0.8) to catch cases where Whisper slightly
                // under-reports the end time of a stretched word.
                // Require at least 4 chars: very short words (≤3 chars) have noisy timing
                // ratios and produce unreliable stretch signals.
                var isStretched = duration >= 0.6 && ratio >= stretchThresholdRatio && cleanWhisper.count >= 4
                
                if isStretched {
                    // WhisperKit Silence-Absorption Heuristic:
                    // Cancel stretch detection if a silence event is clearly associated with
                    // this word's Whisper timestamp (i.e. Whisper absorbed the silence into the word).
                    //
                    // Rules:
                    //  • .pause events: cancel on proximity OR overlap (long silences are always absorbed)
                    //  • .shortSilence events: cancel ONLY if the silence meaningfully overlaps (>0.2s)
                    //    the word's timestamp window — this catches e.g. a 0.8s shortSilence sitting
                    //    inside the word span, while ignoring normal micro-gaps between adjacent words.
                    let proximityThreshold: Double = 0.8
                    let absorptionDetected = audioEvents.contains { silence in
                        let overlap = min(segment.end, silence.end) - max(segment.start, silence.start)
                        if silence.type == .pause {
                            let nearEnd = abs(silence.start - segment.end) < proximityThreshold
                            let nearStart = abs(silence.end - segment.start) < proximityThreshold
                            return nearEnd || nearStart || overlap > 0
                        } else {
                            // .shortSilence: only cancel when it physically sits inside the word span
                            return overlap > 0.2
                        }
                    }
                    if absorptionDetected {
                        print("DEBUG AcousticStretch: Ignored [\(cleanToken)] due to adjacent silence (Whisper timestamp bug).")
                        isStretched = false
                    }
                }
                if !isStretched && segmentIndex < wordSegments.count {
                    let nextSegment = wordSegments[segmentIndex]
                    let gapToNext = nextSegment.start - segment.end
                    let nextDuration = nextSegment.end - nextSegment.start
                    let nextWord = nextSegment.word.trimmingCharacters(in: trimSet)
                    let nextCharCount = Double(max(1, nextWord.count))
                    let nextRatio = nextDuration / nextCharCount
                    
                    // Check if current word ends with a stretchable sound (vowel)
                    let stretchableVowels: Set<Character> = ["a", "e", "i", "o", "u"]
                    let endsWithStretchable = cleanToken.last.map { stretchableVowels.contains($0) } ?? false
                    
                    // Check if next word is adjacent to a silence event (its duration is inflated)
                    let proximityThreshold: Double = 0.8
                    let nextNearSilence = audioEvents.contains { silence in
                        let nearEnd = abs(silence.start - nextSegment.end) < proximityThreshold
                        let nearStart = abs(silence.end - nextSegment.start) < proximityThreshold
                        let overlaps = min(nextSegment.end, silence.end) - max(nextSegment.start, silence.start) > 0
                        return nearEnd || nearStart || overlaps
                    }
                    
                    // Use dynamic baseline for the 'stolen' word check
                    // The next word doesn't need to cross the FULL stretch threshold to be a thief,
                    // just be suspiciously longer than average (e.g. 1.5x average).
                    if gapToNext < 0.15 && nextRatio > (avgRatio * 1.5) && nextNearSilence && endsWithStretchable {
                        // Redistribute: estimate the next word's true duration (using true baseline), give excess back
                        let expectedNextDuration = max(0.5, nextCharCount * avgRatio)
                        let stolenDuration = max(0, nextDuration - expectedNextDuration)
                        let redistributedDuration = duration + stolenDuration
                        let redistributedRatio = redistributedDuration / max(1.0, charCount)
                        
                        // Check if the REDISTRIBUTED duration meets the stretch criteria
                        // (Use slightly looser redistributed thresholds since estimation isn't perfect)
                        if redistributedDuration >= 0.7 && redistributedRatio >= (stretchThresholdRatio * 0.9) {
                            print("DEBUG AcousticStretch: Duration Redistribution: '\(cleanToken)' actual=\(String(format: "%.2f", duration))s + stolen=\(String(format: "%.2f", stolenDuration))s from '\(nextWord)' → total=\(String(format: "%.2f", redistributedDuration))s, ratio=\(String(format: "%.3f", redistributedRatio)) (threshold=\(String(format: "%.3f", stretchThresholdRatio))) → STRETCHED")
                            isStretched = true
                        }
                    }
                }
                
                if isStretched {
                    print("DEBUG AcousticStretch: [\(cleanToken)] dur=\(String(format: "%.2f", duration))s, chars=\(Int(charCount)), ratio=\(String(format: "%.3f", ratio)) (threshold=\(String(format: "%.3f", stretchThresholdRatio))) -> STRETCHED")
                }
                return isStretched
            }
        }
        
        // If no match was found in the lookahead window, DO NOT advance segmentIndex.
        // This ensures the next NLP token has a chance to match the current Whisper segment.
        return false
    }
    
    private func phraseCount(in text: String) -> Int {
        let lowercased = text.lowercased()
        return fillerPhrases.reduce(0) { count, phrase in
            count + lowercased.components(separatedBy: phrase).count - 1
        }
    }
}

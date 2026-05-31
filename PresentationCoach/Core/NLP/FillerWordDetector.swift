import Foundation
import NaturalLanguage

struct FillerResult {
    let fillerCount: Int
    let totalWords: Int
    let highlighted: [(word: String, isFiller: Bool)]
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
            let isAcousticStretch = isAcousticallyStretched(segmentIndex: &segmentIndex, wordSegments: wordSegments, audioEvents: audioEvents, tokenWord: tokenWord)
            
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
            highlighted: highlighted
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
    
    private func isAcousticallyStretched(segmentIndex: inout Int, wordSegments: [WordSegment], audioEvents: [FillerEvent], tokenWord: String) -> Bool {
        while segmentIndex < wordSegments.count {
            let segment = wordSegments[segmentIndex]
            let whisperWord = segment.word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            
            segmentIndex += 1 // Always advance to prevent infinite loops
            
            if whisperWord.contains(tokenWord.lowercased()) {
                let duration = segment.end - segment.start
                let charCount = Double(tokenWord.count)
                var isStretched = duration >= 1.2 && (duration / max(1.0, charCount)) >= 0.15
                
                if isStretched {
                    // Prevent false positives caused by WhisperKit absorbing adjacent silence into a word.
                    let proximityThreshold: Double = 0.8
                    let nearSilence = audioEvents.contains { silence in
                        let silenceStartsNearWordEnd = abs(silence.start - segment.end) < proximityThreshold
                        let silenceEndsNearWordStart = abs(silence.end - segment.start) < proximityThreshold
                        let overlaps = min(segment.end, silence.end) - max(segment.start, silence.start) > 0
                        return silenceStartsNearWordEnd || silenceEndsNearWordStart || overlaps
                    }
                    if nearSilence {
                        print("DEBUG AcousticStretch: Ignored [\(tokenWord)] because it is adjacent to a silence/pause event (WhisperKit timestamp absorption).")
                        isStretched = false
                    }
                }
                
                // Duration Redistribution Heuristic:
                // WhisperKit sometimes "steals" the stretched portion of a word and assigns it
                // to the NEXT word's timestamp. Example:
                //   "presentasiiii" → Word[8] 'presentasi' 0.9s + Word[9] 'mengenai' 3.3s
                // The 3.3s of "mengenai" is inflated because it absorbed the "iiiii" stretch.
                // We detect this by checking if the next word has an abnormally high duration/char
                // ratio AND is adjacent to a silence event, then redistribute the excess back.
                if !isStretched && segmentIndex < wordSegments.count {
                    let nextSegment = wordSegments[segmentIndex]
                    let gapToNext = nextSegment.start - segment.end
                    let nextDuration = nextSegment.end - nextSegment.start
                    let nextWord = nextSegment.word.trimmingCharacters(in: .whitespacesAndNewlines)
                    let nextCharCount = Double(max(1, nextWord.count))
                    let nextRatio = nextDuration / nextCharCount
                    
                    // Check if current word ends with a stretchable sound (vowel)
                    let stretchableVowels: Set<Character> = ["a", "e", "i", "o", "u"]
                    let lastChar = tokenWord.lowercased().last
                    let endsWithStretchable = lastChar.map { stretchableVowels.contains($0) } ?? false
                    
                    // Check if next word is adjacent to a silence event (its duration is inflated)
                    let nextNearSilence = audioEvents.contains { silence in
                        let nearEnd = abs(silence.start - nextSegment.end) < 0.8
                        let nearStart = abs(silence.end - nextSegment.start) < 0.8
                        let overlaps = min(nextSegment.end, silence.end) - max(nextSegment.start, silence.start) > 0
                        return nearEnd || nearStart || overlaps
                    }
                    
                    if gapToNext < 0.15 && nextRatio > 0.25 && nextNearSilence && endsWithStretchable {
                        // Redistribute: estimate the next word's true duration, give excess back
                        let expectedNextDuration = max(0.5, nextCharCount * 0.08)
                        let stolenDuration = max(0, nextDuration - expectedNextDuration)
                        let redistributedDuration = duration + stolenDuration
                        let redistributedRatio = redistributedDuration / max(1.0, charCount)
                        
                        if redistributedDuration >= 1.5 && redistributedRatio >= 0.15 {
                            print("DEBUG AcousticStretch: Duration Redistribution: '\(tokenWord)' actual=\(String(format: "%.2f", duration))s + stolen=\(String(format: "%.2f", stolenDuration))s from '\(nextWord)' → total=\(String(format: "%.2f", redistributedDuration))s, ratio=\(String(format: "%.3f", redistributedRatio)) → STRETCHED")
                            isStretched = true
                        }
                    }
                }
                
                if isStretched {
                    print("DEBUG AcousticStretch: NLToken=[\(tokenWord)] WhisperSegment=[\(segment.word)] | dur=\(String(format: "%.2f", duration))s, chars=\(Int(charCount)), ratio=\(String(format: "%.3f", duration / max(1.0, charCount))) -> STRETCHED")
                }
                return isStretched
            }
        }
        
        print("DEBUG: Sync mismatch! Could not find Whisper segment for NLToken:[\(tokenWord)]")
        return false
    }
    
    private func phraseCount(in text: String) -> Int {
        let lowercased = text.lowercased()
        return fillerPhrases.reduce(0) { count, phrase in
            count + lowercased.components(separatedBy: phrase).count - 1
        }
    }
}

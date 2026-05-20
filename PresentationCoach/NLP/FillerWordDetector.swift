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
    
    func analyze(_ text: String) -> FillerResult {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        
        var words: [String] = []
        var isFillers: [Bool] = []
        
        // We enumerate over the raw text so we can inspect punctuation
        // attached to tokens (e.g. "maybe..." where "..." is part of the token).
        // NLTokenizer strips punctuation from ranges, so we widen each range
        // to include any immediately trailing punctuation in the original string.
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let tokenWord = String(text[range]).lowercased()
            
            // Build a raw token that includes trailing punctuation characters
            // so isStretchedWord can detect trailing ellipsis ("maybe...").
            let rawToken = rawTokenWithTrailingPunctuation(
                text: text,
                tokenRange: range,
                tokenWord: tokenWord
            )
            
            words.append(tokenWord)
            
            let isFiller = fillerSet.contains(tokenWord)
                || isRepetitionSound(tokenWord)
                || isStretchedWord(rawToken)
            isFillers.append(isFiller)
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
        
        // Must have 2+ repeated trailing chars, but must NOT be a pure-repetition
        // sound (those are handled by isRepetitionSound).
        let isPureRepetition = Set(chars).count == 1
        return trailingCount >= 2 && !isPureRepetition
    }
    
    private func phraseCount(in text: String) -> Int {
        let lowercased = text.lowercased()
        return fillerPhrases.reduce(0) { count, phrase in
            count + lowercased.components(separatedBy: phrase).count - 1
        }
    }
}

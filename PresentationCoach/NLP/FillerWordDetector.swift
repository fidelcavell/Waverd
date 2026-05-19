import Foundation
import NaturalLanguage

struct FillerResult {
    let fillerCount: Int
    let totalWords: Int
    let highlighted: [(word: String, isFiller: Bool)]

    var fillerRatio: Double {
        totalWords > 0 ? Double(fillerCount) / Double(totalWords) : 0
    }
}

struct FillerWordDetector {
    static let defaultFillers: Set<String> = [
        // Hesitation sounds — WhisperKit now transcribes these as-is
        "eh", "ah", "oh", "um", "em", "hm", "hmm",
        // Stretched hesitations Whisper may transcribe literally
        "eee", "eeee", "eeeee", "ahh", "ohh", "uhh",
        // Common Indonesian fillers
        "anu", "apa", "gitu", "gini", "kan", "dong", "deh", "sih",
        "lho", "loh", "nah", "nih", "tuh", "yah", "ya", "ha",
        // Discourse markers
        "jadi", "terus", "tapi", "soalnya", "kayak", "kaya",
        "basically", "literally", "actually", "pokoknya", "intinya",
        // Informal
        "udah", "gimana", "emang", "memang", "beneran"
    ]

    private let fillerSet: Set<String>
    private let fillerPhrases: [String]

    init() {
        if let url = Bundle.main.url(forResource: "FillerWords", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([String].self, from: data) {
            let normalized = list.map { $0.lowercased() }
            fillerSet = Set(normalized.filter { !$0.contains(" ") })
            fillerPhrases = normalized.filter { $0.contains(" ") }
        } else {
            fillerSet = Self.defaultFillers
            fillerPhrases = [
                "ya kan", "gitu kan", "tau gak", "tau nggak", "gimana ya",
                "kayak gitu", "semacam itu", "dan lain lain", "dan sebagainya",
                "maksud saya", "maksud aku", "dalam artian", "dengan kata lain",
                "pada dasarnya", "kurang lebih", "kira kira"
            ]
        }
    }

    func analyze(_ text: String) -> FillerResult {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text

        var words: [String] = []
        var isFillers: [Bool] = []

        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let word = String(text[range]).lowercased()
            words.append(word)

            // Exact match OR repetition-pattern match (e.g. "eeeeeee")
            let isFiller = fillerSet.contains(word) || isRepetitionSound(word)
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

    /// Detects words that are a single repeated character (e.g. "eeeee", "ahhhh").
    /// WhisperKit will now transcribe these literally, so we catch them here.
    private func isRepetitionSound(_ word: String) -> Bool {
        guard word.count >= 2 else { return false }
        let chars = Set(word)
        // Single repeated vowel or common hesitation consonant
        let hesitationChars: Set<Character> = ["e", "a", "o", "u", "h", "m", "n"]
        return chars.count == 1 && !chars.isDisjoint(with: hesitationChars)
    }

    private func phraseCount(in text: String) -> Int {
        let lowercased = text.lowercased()
        return fillerPhrases.reduce(0) { count, phrase in
            count + lowercased.components(separatedBy: phrase).count - 1
        }
    }
}

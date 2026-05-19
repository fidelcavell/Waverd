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
        "um", "uh", "erm", "like", "basically", "literally", "actually",
        "right", "so", "okay", "well", "just", "really"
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
            fillerPhrases = ["you know", "i mean", "kind of", "sort of"]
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
            isFillers.append(fillerSet.contains(word))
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
    
    private func phraseCount(in text: String) -> Int {
        let lowercased = text.lowercased()
        return fillerPhrases.reduce(0) { count, phrase in
            count + lowercased.components(separatedBy: phrase).count - 1
        }
    }
}

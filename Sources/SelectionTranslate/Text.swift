import Foundation
import NaturalLanguage

enum Passage {
    static func language(_ text: String) -> String {
        // Brief selections often have very little context, especially in English articles.
        if text.unicodeScalars.allSatisfy({ $0.isASCII || !CharacterSet.letters.contains($0) }),
           text.split(whereSeparator: { $0.isWhitespace }).count <= 2 { return "en" }
        let detector = NLLanguageRecognizer()
        detector.processString(String(text.prefix(3000)))
        return detector.dominantLanguage?.rawValue ?? "en"
    }

    // Keep paragraph breaks. Prefer sentence boundaries for exceptionally long selections.
    static func chunks(_ text: String, limit: Int = 900) -> [String] {
        var result = [String]()
        for line in text.components(separatedBy: "\n") {
            var part = line[...]
            while part.prefix(limit + 1).count > limit {
                let prefix = part.prefix(limit)
                let tail = prefix.dropFirst(limit / 3)
                let stop = tail.lastIndex(where: { ".!?。！？".contains($0) }) ?? tail.lastIndex(where: { $0.isWhitespace }) ?? prefix.index(before: prefix.endIndex)
                let next = part.index(after: stop)
                result.append(String(part[..<next]))
                part = part[next...]
            }
            result.append(String(part))
        }
        return result
    }
}

// Swift 5 | iOS 16+ | autocorrect + suggestions on top of UITextChecker
import UIKit

final class AutocorrectEngine {
    private let checker = UITextChecker()

    /// Up to `limit` completions/corrections for the word being typed.
    func suggestions(for word: String, language: String, limit: Int = 3) -> [String] {
        guard !word.isEmpty else { return [] }
        let range = NSRange(location: 0, length: (word as NSString).length)
        var out: [String] = []

        let completions = checker.completions(forPartialWordRange: range, in: word, language: language) ?? []
        out.append(contentsOf: completions.prefix(limit))

        if out.count < limit {
            let missRange = checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language)
            if missRange.location != NSNotFound {
                let guesses = checker.guesses(forWordRange: missRange, in: word, language: language) ?? []
                for g in guesses where !out.contains(g) { out.append(g); if out.count >= limit { break } }
            }
        }
        return Array(out.prefix(limit))
    }

    /// Best replacement for a finished word, or nil when the word is fine / no confident fix exists.
    func correction(for word: String, language: String, layoutSwapFix: Bool) -> String? {
        guard word.count >= 2, word.rangeOfCharacter(from: .letters) != nil else { return nil }
        // skip acronyms, CamelCase and anything with digits/underscores (iOS, WiFi, user_1)
        if word.dropFirst().contains(where: { $0.isUppercase || $0.isNumber || $0 == "_" }) { return nil }
        let ns = word as NSString
        let full = NSRange(location: 0, length: ns.length)

        let miss = checker.rangeOfMisspelledWord(in: word, range: full, startingAt: 0, wrap: false, language: language)
        guard miss.location != NSNotFound else { return nil }   // spelled correctly

        if layoutSwapFix, word.count >= 3, let swapped = swapCandidate(word) { return swapped }

        let guesses = checker.guesses(forWordRange: miss, in: word, language: language) ?? []
        // only accept close fixes: unknown names/brands must not be rewritten into other words
        let maxDist = word.count >= 5 ? 2 : 1
        guard let best = guesses.first(where: {
            Self.editDistance($0.lowercased(), word.lowercased()) <= maxDist
        }) else { return nil }
        return matchCase(best, like: word)
    }

    /// Adds a word to the device dictionary so it is no longer flagged (called when the user undoes a correction).
    func learn(_ word: String) {
        if !UITextChecker.hasLearnedWord(word) { UITextChecker.learnWord(word) }
    }

    /// Levenshtein distance, pure function.
    static func editDistance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            prev = cur
        }
        return prev[y.count]
    }

    /// Word typed on the wrong layout: valid in the other language and invalid in the current one.
    private func swapCandidate(_ word: String) -> String? {
        let isLatin = word.unicodeScalars.allSatisfy { $0.isASCII }
        let candidate = isLatin ? LayoutSwap.toRussian(word) : LayoutSwap.toEnglish(word)
        let lang = isLatin ? "ru_RU" : "en_US"
        let r = NSRange(location: 0, length: (candidate as NSString).length)
        let m = checker.rangeOfMisspelledWord(in: candidate, range: r, startingAt: 0, wrap: false, language: lang)
        return m.location == NSNotFound ? candidate : nil
    }

    private func matchCase(_ replacement: String, like original: String) -> String {
        if original == original.uppercased(), original.count > 1 { return replacement.uppercased() }
        if let f = original.first, f.isUppercase { return replacement.prefix(1).uppercased() + replacement.dropFirst() }
        return replacement
    }
}

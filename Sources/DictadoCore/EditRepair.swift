import Foundation

/// Keeps the good part of an AI edit that failed `EditVerifier` (ADR 0013).
///
/// Small models sometimes swap a word for a synonym ("pulso" → "pulse"), translate
/// a term ("status" → "estado") or add a word, while also doing useful work:
/// removing fillers, making a list, fixing punctuation. Throwing the whole edit
/// away loses that work. Instead, the edit is aligned word by word with the
/// dictation and:
/// - words the model **replaced** go back to the dictated words, in place;
/// - words the model **added** are removed;
/// - its removals, allowed changes and formatting are kept.
///
/// The result, by construction, only contains dictated words, so it passes the
/// verifier unless it removed too much (then the caller pastes the dictation).
public enum EditRepair {
    public static func repair(original: String, edited: String, keywords: [String] = []) -> String {
        let source = EditVerifier.words(original)
        let sourceTokens = tokens(in: original)
        let editedTokens = tokens(in: edited)
        guard source.count == sourceTokens.count, !editedTokens.isEmpty else { return original }
        let keywordWords = Set(keywords.flatMap { EditVerifier.words($0) })

        let pairs = align(source: source, edited: editedTokens.map(\.word), keywords: keywordWords)

        // Walk the alignment and collect the fixes on the edited text.
        var fixes: [(range: Range<String.Index>, replacement: String)] = []
        var previous = (source: -1, edited: -1)
        for pair in pairs + [(source.count, editedTokens.count)] {
            let editedGap = (previous.edited + 1)..<pair.1
            let sourceGap = (previous.source + 1)..<pair.0
            if !editedGap.isEmpty {
                let range = editedTokens[editedGap.lowerBound].range.lowerBound..<editedTokens[editedGap.upperBound - 1].range.upperBound
                if sourceGap.isEmpty {
                    fixes.append((range, ""))                         // added words: drop
                } else {
                    let dictated = sourceGap.map { String(original[sourceTokens[$0].range]) }.joined(separator: " ")
                    fixes.append((range, dictated))                   // replaced words: restore
                }
            }
            previous = (pair.0, pair.1)
        }

        var text = edited
        for fix in fixes.reversed() {
            text.replaceSubrange(fix.range, with: fix.replacement)
        }
        return tidy(text)
    }

    // MARK: - Alignment

    /// Longest common subsequence of compatible words (exact, accent, ending or
    /// keyword), preferring exact matches. Returns matched index pairs in order.
    static func align(source: [String], edited: [String], keywords: Set<String>) -> [(Int, Int)] {
        let n = source.count, m = edited.count
        let foldedSource = source.map(EditVerifier.fold), foldedEdited = edited.map(EditVerifier.fold)
        func weight(_ i: Int, _ j: Int) -> Int {
            switch EditVerifier.match(edited[j], source[i], foldedEdited[j], foldedSource[i], keywords: keywords) {
            case .some(.none): return 3
            case .some(.some): return 2
            case .none: return 0
            }
        }
        var score = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
        for i in stride(from: n - 1, through: 0, by: -1) {
            for j in stride(from: m - 1, through: 0, by: -1) {
                let w = weight(i, j)
                score[i][j] = max(score[i + 1][j], score[i][j + 1], w > 0 ? score[i + 1][j + 1] + w : 0)
            }
        }
        var pairs: [(Int, Int)] = []
        var i = 0, j = 0
        while i < n, j < m {
            let w = weight(i, j)
            if w > 0, score[i][j] == score[i + 1][j + 1] + w {
                pairs.append((i, j))
                i += 1
                j += 1
            } else if score[i + 1][j] >= score[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        return pairs
    }

    // MARK: - Text

    struct Token {
        var word: String
        var range: Range<String.Index>
    }

    /// Same word rules as `EditVerifier.words`, with positions in the text.
    static func tokens(in text: String) -> [Token] {
        var result: [Token] = []
        var start: String.Index?
        var index = text.startIndex
        func close(_ end: String.Index) {
            guard let s = start else { return }
            let raw = text[s..<end]
            let word = EditVerifier.words(String(raw))
            if let first = word.first, word.count == 1 {
                // Trim apostrophes at the edges, like `words` does.
                var lower = s, upper = end
                while lower < upper, "'’".contains(text[lower]) { lower = text.index(after: lower) }
                while upper > lower, "'’".contains(text[text.index(before: upper)]) { upper = text.index(before: upper) }
                result.append(Token(word: first, range: lower..<upper))
            }
            start = nil
        }
        while index < text.endIndex {
            let c = text[index]
            if c.isLetter || c.isNumber || c == "'" || c == "’" {
                if start == nil { start = index }
            } else {
                close(index)
            }
            index = text.index(after: index)
        }
        close(text.endIndex)
        return result
    }

    /// Cleans the spaces left by removed words: no double spaces, no space
    /// before punctuation, no empty list items, no trailing spaces on a line.
    static func tidy(_ text: String) -> String {
        var t = text
        t = t.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #" +([,.;:!?…])"#, with: "$1", options: .regularExpression)
        t = t.replacingOccurrences(of: #"([,;:])(?=[,.;:])"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"(?m)^[ \t]*[-•*][ \t]*[,.;:]?[ \t]*$\n?"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"(?m)[ \t]+$"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"(?m)^[ \t]+(?=[^\s-•*])"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

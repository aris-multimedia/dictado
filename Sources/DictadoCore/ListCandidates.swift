import Foundation

/// Finds sentences that look like an enumeration, so the AI editor can turn
/// them into a list (ADR 0013).
///
/// A small model makes a perfect list from "llevo agua, fruta, crema solar,
/// gorra y chubasquero" on its own, but not when that sentence is buried
/// in 100 words of dictation. So the code spots the candidates and the model
/// gets each one alone.
public enum ListCandidates {
    /// "y", "e", "i", "o", "u", "and", "or", "ni": the word before the last item.
    static let conjunctions: Set<String> = ["y", "e", "i", "o", "u", "and", "or", "ni"]

    /// Sentences of `text` that look like a list of 3+ items and are not one already.
    public static func sentences(in text: String) -> [String] {
        split(text).filter(looksLikeEnumeration)
    }

    /// Three or more items: "a, b y c" (a conjunction before the last item) or
    /// "a, b, c, d" (three commas). Two commas alone ("Hola, Marta, buenos
    /// días") are not enough.
    public static func looksLikeEnumeration(_ sentence: String) -> Bool {
        guard !sentence.contains("\n- "), !sentence.hasPrefix("- ") else { return false }
        // Quoted words are not items: "cuando digo «ah, no, perdona»…".
        let unquoted = sentence.replacingOccurrences(of: #"«[^»]*»|"[^"]*"|“[^”]*”"#, with: "", options: .regularExpression)
        let pieces = unquoted.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let commas = pieces.count - 1
        guard commas >= 1, let last = pieces.last else { return false }
        var lastWords = EditVerifier.words(String(last))
        // Oxford comma: "a changelog, and a signed build".
        let oxford = commas >= 2 && lastWords.first.map(conjunctions.contains) == true
        if oxford { lastWords.removeFirst() }
        let conjunctionBeforeLast = oxford || lastWords.dropFirst().contains { conjunctions.contains($0) }
        let items = pieces.count + (conjunctionBeforeLast && !oxford ? 1 : 0)
        // The items themselves are short (words, not clauses). The last piece
        // holds two items when it has the conjunction: "a changelog and a build".
        var itemPieces = pieces.dropFirst().dropLast().map { EditVerifier.words(String($0)) }
        if conjunctionBeforeLast, !oxford, let cut = lastWords.lastIndex(where: { conjunctions.contains($0) }) {
            itemPieces.append(Array(lastWords[..<cut]))
            itemPieces.append(Array(lastWords[(cut + 1)...]))
        } else {
            itemPieces.append(lastWords)
        }
        let shortItems = itemPieces.filter { !$0.isEmpty && $0.count <= 4 }.count
        return items >= 3 && shortItems >= 2 && (conjunctionBeforeLast || commas >= 3)
    }

    /// Words that cannot be a list item on their own: a "list" of them means
    /// the model split a phrase ("- quítalo - del - texto - final").
    static let functionWords: Set<String> = [
        "de", "del", "la", "el", "los", "las", "lo", "un", "una", "y", "o", "a", "al", "en", "que", "por", "para", "con",
        "i", "els", "les", "amb", "per", "the", "of", "to", "and", "or", "in", "on", "for", "with",
    ]

    /// A list from the model is accepted only if every item is a real item.
    public static func isPlausibleList(_ text: String) -> Bool {
        let items = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("- ") }
            .map { EditVerifier.words(String($0.dropFirst(2))) }
        guard items.count >= 3 else { return false }
        return !items.contains { $0.isEmpty || ($0.count == 1 && functionWords.contains($0[0])) }
    }

    /// Puts `list` (the model's version of `sentence`) in place of the
    /// sentence, as a block of its own: the text before and after stays in
    /// its paragraphs. Returns nil if the sentence is not in the text.
    public static func replace(_ sentence: String, with list: String, in text: String) -> String? {
        guard let range = text.range(of: sentence) else { return nil }
        let before = text[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
        let after = text[range.upperBound...].trimmingCharacters(in: .whitespaces)
        var result = before
        if !result.isEmpty { result += result.hasSuffix("\n") ? "\n" : "\n\n" }
        result += list.trimmingCharacters(in: .whitespacesAndNewlines)
        if !after.isEmpty { result += (after.hasPrefix("\n") ? "\n" : "\n\n") + after }
        return result.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
    }

    /// Sentences, keeping their final punctuation. Lines of a list are skipped.
    static func split(_ text: String) -> [String] {
        var sentences: [String] = []
        for line in text.components(separatedBy: .newlines) where !line.trimmingCharacters(in: .whitespaces).hasPrefix("- ") {
            var current = ""
            for character in line {
                current.append(character)
                if ".?!".contains(character) {
                    let sentence = current.trimmingCharacters(in: .whitespaces)
                    if !sentence.isEmpty { sentences.append(sentence) }
                    current = ""
                }
            }
            let rest = current.trimmingCharacters(in: .whitespaces)
            if !rest.isEmpty { sentences.append(rest) }
        }
        return sentences
    }
}

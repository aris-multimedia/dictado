import Foundation

/// Deterministic layout rules applied to the editor's output (ADR 0013).
/// The model proposes; these rules keep the result readable.
public enum TextStructure {
    // MARK: Sentences

    /// Sentences in order, keeping their punctuation. A list block (an intro
    /// line plus "- " items) counts as one sentence so it is never split.
    public static func sentences(_ text: String) -> [String] {
        var result: [String] = []
        for block in text.components(separatedBy: "\n\n") {
            let trimmed = block.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if trimmed.contains("\n- ") || trimmed.hasPrefix("- ") {
                result.append(trimmed)
                continue
            }
            var current = ""
            let flat = trimmed.replacingOccurrences(of: "\n", with: " ")
            var index = flat.startIndex
            while index < flat.endIndex {
                let character = flat[index]
                current.append(character)
                let next = flat.index(after: index)
                let endsHere = ".?!".contains(character)
                    && (next == flat.endIndex || flat[next] == " ")
                    && !current.hasSuffix("...")
                if endsHere {
                    result.append(current.trimmingCharacters(in: .whitespaces))
                    current = ""
                }
                index = next
            }
            let rest = current.trimmingCharacters(in: .whitespaces)
            if !rest.isEmpty { result.append(rest) }
        }
        return result
    }

    // MARK: Paragraphs from the structure pass

    /// Builds the text with a paragraph break before each sentence in `breaks`
    /// (1-based, as the model numbers them), keeping only sensible ones: each
    /// paragraph has at least `minWords`, and a sentence that starts in
    /// lowercase continues the previous one. Lists always stand apart.
    public static func paragraphs(_ sentences: [String], breaks: Set<Int>, minWords: Int = 25) -> String {
        var result = ""
        var wordsInParagraph = 0
        for (offset, sentence) in sentences.enumerated() {
            let number = offset + 1
            let isList = sentence.contains("\n- ") || sentence.hasPrefix("- ")
            let previousWasList = offset > 0 && (sentences[offset - 1].contains("\n- ") || sentences[offset - 1].hasPrefix("- "))
            let startsLower = sentence.first(where: { $0.isLetter })?.isLowercase ?? false
            let wanted = breaks.contains(number) && wordsInParagraph >= minWords && !startsLower
            if result.isEmpty {
                result = sentence
            } else if isList || previousWasList || wanted {
                result += "\n\n" + sentence
                wordsInParagraph = 0
            } else {
                result += " " + sentence
            }
            wordsInParagraph += EditVerifier.words(sentence).count
        }
        return result
    }

    /// Numbers from the model's answer ("3, 7" or "none").
    public static func breakNumbers(from answer: String) -> Set<Int> {
        Set(answer.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) })
    }

    /// What is kept of the editor's output for one unit: its lists (if they
    /// are real lists) but not its paragraphs, which need the whole text; plus
    /// capital letters. An email keeps its own layout.
    public static func cleanUnitEdit(_ text: String, keepLayout: Bool = false) -> String {
        let lists = unwrapWeakLists(text)
        return capitalizeSentenceStarts(keepLayout ? lists : TranscriptAssembler.keepOnlyListBreaks(lists))
    }

    // MARK: Cleanups

    /// Capital letter at the start of the text, of each paragraph and line,
    /// and after ". ", "? ", "! " (also behind "¿" and "¡"). Not after "…".
    public static func capitalizeSentenceStarts(_ text: String) -> String {
        var characters = Array(text)
        var capitalizeNext = true
        var index = 0
        while index < characters.count {
            let c = characters[index]
            if capitalizeNext, c.isLetter {
                characters[index] = Character(String(c).uppercased())
                capitalizeNext = false
            } else if c.isLetter || c.isNumber {
                capitalizeNext = false
            }
            if c == "\n" {
                capitalizeNext = true
            } else if ".?!".contains(c) {
                let isEllipsis = index >= 2 && characters[index - 1] == "." && characters[index - 2] == "."
                let next = index + 1 < characters.count ? characters[index + 1] : " "
                capitalizeNext = !isEllipsis && (next == " " || next == "\n")
            }
            index += 1
        }
        return String(characters)
    }

    /// A "list" of fewer than three items, or of long clauses, goes back to
    /// prose: it is a sentence the model chopped, not a list.
    public static func unwrapWeakLists(_ text: String, maxItemWords: Int = 10) -> String {
        let blocks = text.components(separatedBy: "\n\n").map { block -> String in
            let lines = block.components(separatedBy: "\n")
            let items = lines.filter { $0.trimmingCharacters(in: .whitespaces).hasPrefix("- ") }
            guard !items.isEmpty else { return block }
            let itemWords = items.map { EditVerifier.words($0).count }
            let weak = items.count < 3 || itemWords.reduce(0, +) / items.count > maxItemWords
            guard weak else { return block }
            return lines.map { line -> String in
                let t = line.trimmingCharacters(in: .whitespaces)
                return t.hasPrefix("- ") ? String(t.dropFirst(2)) : t
            }.joined(separator: " ").replacingOccurrences(of: ": ", with: " ")
        }
        return blocks.joined(separator: "\n\n")
    }
}

import Foundation

/// Joins the transcribed segments of one dictation into the final text.
///
/// Paragraphs come from pauses (ADR 0012): a long silence between segments
/// starts a new paragraph, but only if the previous segment ended a sentence.
/// A long pause mid-sentence ("y luego… el martes") is someone thinking, not
/// a new paragraph, so it is joined with a space. So is a segment that starts
/// in lowercase: Whisper only does that when the sentence goes on.
///
/// Whisper treats every segment as a complete text, so a cut mid-sentence
/// leaves marks: a period where a comma belonged ("con Apple. que son 99") or
/// a capital after a comma ("Barcelona, A las 10"). `smooth` repairs those two
/// cases at space joins.
public enum TranscriptAssembler {
    public struct Part: Equatable, Sendable {
        public var text: String
        /// Silence before this part, in seconds (from `SpeechSegment.pauseBefore`).
        public var pauseBefore: Double

        public init(text: String, pauseBefore: Double) {
            self.text = text
            self.pauseBefore = pauseBefore
        }
    }

    /// Pause that starts a new paragraph (without the AI editor; with it, the
    /// structure pass decides). Long, because people also pause to think.
    public static let paragraphPause: Double = 2.0
    /// ...and only when the current paragraph already has some body.
    public static let minParagraphWords = 25

    public static func join(_ parts: [Part], paragraphs: Bool = true,
                            paragraphPause: Double = paragraphPause,
                            minParagraphWords: Int = minParagraphWords) -> String {
        var result = ""
        for part in parts {
            let text = part.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            if result.isEmpty {
                result = text
                continue
            }
            // A segment that starts in lowercase continues the sentence (the
            // speaker paused to think), even after a period: never a paragraph.
            let continues = text.first?.isLowercase ?? false
            let currentParagraph = result.components(separatedBy: "\n\n").last ?? result
            let newParagraph = paragraphs
                && part.pauseBefore >= paragraphPause
                && endsSentence(result)
                && !continues
                && EditVerifier.words(currentParagraph).count >= minParagraphWords
            // Lists from the AI editor (ADR 0013) always sit on their own lines.
            let previousEndsList = isListLine(result.components(separatedBy: "\n").last ?? "")
            let nextStartsList = isListLine(text)
            if previousEndsList && nextStartsList {
                result += "\n" + text
            } else if previousEndsList || nextStartsList {
                result += "\n\n" + text
            } else if newParagraph {
                result += "\n\n" + text
            } else {
                let joined = smooth(previous: result, next: text)
                result = joined.previous + " " + joined.next
            }
        }
        return result
    }

    /// Function words that start a clause; after a comma they are never
    /// capitalised. Proper nouns are left alone.
    static let clauseWords: Set<String> = [
        // Spanish
        "a", "al", "y", "e", "o", "u", "ni", "pero", "porque", "que", "para", "por", "si", "cuando",
        "aunque", "como", "con", "de", "del", "en", "el", "la", "los", "las", "lo", "un", "una",
        "pues", "luego", "entonces", "sino", "mientras", "donde", "ya", "también", "tampoco",
        // Catalan ("i" is left out: it would break the English "I")
        "però", "perquè", "doncs", "amb", "els", "les", "per", "quan", "on",
        // English
        "and", "but", "or", "so", "because", "that", "to", "the", "if", "when", "then", "with", "for",
    ]

    static func smooth(previous: String, next: String) -> (previous: String, next: String) {
        guard let first = next.first else { return (previous, next) }
        var previous = previous
        var next = next
        if previous.hasSuffix("."), !previous.hasSuffix("..."), first.isLowercase {
            // "…con Apple." + "que son 99" → "…con Apple," + "que son 99"
            previous.removeLast()
            previous += ","
        } else if previous.hasSuffix(","), first.isUppercase {
            let word = next.prefix { $0.isLetter }
            if clauseWords.contains(word.lowercased()) {
                next = word.lowercased() + next.dropFirst(word.count)
            }
        }
        return (previous, next)
    }

    /// Keeps the editor's lists but not its paragraph breaks: in the app,
    /// paragraphs come from the speaker's pauses (ADR 0012), and the editor
    /// works on one segment at a time. Text lines are joined with spaces; a
    /// list stays on its own lines, right after the line that introduces it.
    public static func keepOnlyListBreaks(_ text: String) -> String {
        var blocks: [(text: String, isList: Bool)] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if isListLine(line) {
                blocks.append((line, true))
            } else if let last = blocks.last, !last.isList {
                blocks[blocks.count - 1].text += " " + line
            } else {
                blocks.append((line, false))
            }
        }
        var result = ""
        for (index, block) in blocks.enumerated() {
            if index > 0 {
                let previous = blocks[index - 1]
                result += (previous.isList && !block.isList) ? "\n\n" : "\n"
            }
            result += block.text
        }
        return result
    }

    /// The editor's paragraphs, minus the ones that are a lone short sentence
    /// (it sometimes puts every sentence in its own paragraph): a text
    /// paragraph under `minWords` joins the next one. Lists are kept as they are.
    public static func tidyParagraphs(_ text: String, minWords: Int = 12) -> String {
        var blocks = text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { block -> String in
                // Inside a text block, single line breaks become spaces; list lines stay.
                block.contains(where: { $0 == "\n" }) && !block.components(separatedBy: "\n").contains(where: isListLine)
                    ? block.components(separatedBy: "\n").joined(separator: " ") : block
            }
        func isText(_ block: String) -> Bool { !block.components(separatedBy: "\n").contains(where: isListLine) }
        var index = 0
        while index < blocks.count {
            let block = blocks[index]
            let short = isText(block) && EditVerifier.words(block).count < minWords
            if short, index + 1 < blocks.count, isText(blocks[index + 1]) {
                blocks[index + 1] = block + " " + blocks[index + 1]
                blocks.remove(at: index)
            } else if short, index > 0, isText(blocks[index - 1]), index == blocks.count - 1 {
                blocks[index - 1] += " " + block
                blocks.remove(at: index)
            } else {
                index += 1
            }
        }
        return blocks.joined(separator: "\n\n")
    }

    static func isListLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix("- ") || trimmed.hasPrefix("• ")
    }

    static func endsSentence(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'»”)")))
        // "huevos..." is someone thinking mid-sentence, not the end of it.
        if trimmed.hasSuffix("...") || trimmed.hasSuffix("…") { return false }
        guard let last = trimmed.last else { return false }
        return ".?!:".contains(last)
    }
}

import Foundation

/// Checks that an AI edit of a dictation only removed words and changed the
/// formatting, never added content (ADR 0013).
///
/// Every word of the edited text must come from the original, in the same
/// order. Allowed exceptions, each verifiable:
/// - an accent fixed ("esta" → "está");
/// - a different ending of a word that is there ("quita" → "quitar"), so the
///   grammar agrees after removing a correction;
/// - a word from the user's keyword list that sounds like the dictated one
///   ("Jhonatan" → "Jonathan").
/// Punctuation, capitals, line breaks and list dashes are free.
///
/// If the check fails, the app pastes the unedited transcription instead.
public enum EditVerifier {
    public struct Result: Equatable, Sendable {
        public enum Change: Equatable, Sendable {
            case accent, ending, keyword
        }

        public var isValid: Bool
        /// Why it was rejected, for logs and the eval report.
        public var reason: String?
        /// Indices (in `words(original)`) of the words the edit removed.
        public var removed: [Int]
        /// Original word index → kind of change, for words kept but changed.
        public var changes: [Int: Change]
        public var originalWordCount: Int

        public var removedFraction: Double {
            originalWordCount == 0 ? 0 : Double(removed.count) / Double(originalWordCount)
        }
    }

    /// The edit may remove at most this share of the words... unless it is
    /// only a few words (a short self-correction can be half a sentence).
    public static let maxRemovedFraction = 0.45
    public static let fewWords = 6
    /// ...and never more than this, however short.
    public static let hardMaxRemovedFraction = 0.7

    public static func check(original: String, edited: String, keywords: [String] = [],
                             maxRemovedFraction: Double = maxRemovedFraction) -> Result {
        let input = words(original)
        let output = words(edited)
        let keywordWords = Set(keywords.flatMap { words($0) })

        if output.isEmpty {
            return Result(isValid: input.isEmpty, reason: input.isEmpty ? nil : "empty edit",
                          removed: Array(input.indices), changes: [:], originalWordCount: input.count)
        }
        guard output.count <= input.count else {
            return reject("adds words", input: input)
        }

        // Dynamic programming: cost[i][j] = cheapest way to place the first i
        // edited words on the first j original words, in order. Exact matches
        // cost 0, allowed changes 1. Unplaceable words make it infinite.
        let n = output.count, m = input.count
        let foldedInput = input.map(fold), foldedOutput = output.map(fold)
        func compare(_ i: Int, _ j: Int) -> Result.Change?? {
            match(output[i], input[j], foldedOutput[i], foldedInput[j], keywords: keywordWords)
        }
        let infinity = Int.max / 2
        var cost = [[Int]](repeating: [Int](repeating: infinity, count: m + 1), count: n + 1)
        for j in 0...m { cost[0][j] = 0 }
        for i in 1...n {
            for j in i...m {
                var best = cost[i][j - 1]                 // original word j-1 removed
                if let change = compare(i - 1, j - 1) {
                    let step = change == nil ? 0 : 1
                    best = min(best, cost[i - 1][j - 1] + step)
                }
                cost[i][j] = best
            }
        }
        guard cost[n][m] < infinity else {
            return reject("a word is not in the dictation", input: input)
        }

        // Walk back to find which original words were kept.
        var kept = Set<Int>()
        var changes: [Int: Result.Change] = [:]
        var i = n, j = m
        while i > 0 {
            if j > i, cost[i][j] == cost[i][j - 1] {
                j -= 1
                continue
            }
            if let change = compare(i - 1, j - 1) {
                kept.insert(j - 1)
                if let change { changes[j - 1] = change }
            }
            i -= 1
            j -= 1
        }
        let removed = input.indices.filter { !kept.contains($0) }
        var result = Result(isValid: true, reason: nil, removed: removed, changes: changes,
                            originalWordCount: m)
        let fraction = result.removedFraction
        if fraction > hardMaxRemovedFraction || (fraction > maxRemovedFraction && removed.count > fewWords) {
            result.isValid = false
            result.reason = "removes too much (\(Int(result.removedFraction * 100)) %)"
        } else if let lost = removedSentence(original: original, removed: Set(removed)) {
            // Fillers go word by word; a whole sentence of content must stay
            // (a real question was dropped once).
            result.isValid = false
            result.reason = "removes a sentence: \(lost)"
        }
        return result
    }

    /// A sentence of at least `protectedSentenceWords` words removed entirely.
    public static let protectedSentenceWords = 4

    static func removedSentence(original: String, removed: Set<Int>) -> String? {
        var offset = 0
        for sentence in TextStructure.sentences(original) {
            let count = words(sentence).count
            defer { offset += count }
            guard count >= protectedSentenceWords else { continue }
            if (offset..<(offset + count)).allSatisfy(removed.contains) { return sentence }
        }
        // A question or exclamation inside a sentence ("…, ¿lo cerramos esta
        // semana?") is protected too.
        let pattern = try! NSRegularExpression(pattern: "[¿¡][^?!¿¡]*[?!]")
        let ns = original as NSString
        for match in pattern.matches(in: original, range: NSRange(location: 0, length: ns.length)) {
            let span = ns.substring(with: match.range)
            let count = words(span).count
            guard count >= protectedSentenceWords else { continue }
            let start = words(ns.substring(to: match.range.location)).count
            if (start..<(start + count)).allSatisfy(removed.contains) { return span }
        }
        return nil
    }

    /// Words, lowercased, without punctuation. Accents are kept here and
    /// compared loosely in `match`.
    public static func words(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text.lowercased() {
            if character.isLetter || character.isNumber || character == "'" || character == "’" {
                current.append(character == "’" ? "'" : character)
            } else if !current.isEmpty {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty { result.append(current) }
        return result.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'")) }.filter { !$0.isEmpty }
    }

    // MARK: - Matching

    /// nil = not compatible; .some(nil) = identical; .some(change) = allowed change.
    static func match(_ edited: String, _ original: String, _ a: String, _ b: String,
                      keywords: Set<String>) -> Result.Change?? {
        if edited == original { return .some(nil) }
        if a == b { return .some(.accent) }
        if sameStem(a, b) { return .some(.ending) }
        if keywords.contains(edited), soundsAlike(a, b) { return .some(.keyword) }
        return nil
    }

    /// Same word with another ending: "quita"/"quitar", "línea"/"líneas".
    /// A shared start of at least 4 letters that is nearly the whole shorter
    /// word, so "casa"/"caso" or "para"/"parar" do not pass by accident.
    static func sameStem(_ a: String, _ b: String) -> Bool {
        let shorter = min(a.count, b.count)
        guard shorter >= 4 else { return false }
        let common = zip(a, b).prefix { $0 == $1 }.count
        return common >= 4 && common >= shorter - 2 && abs(a.count - b.count) <= 3
    }

    static func soundsAlike(_ a: String, _ b: String) -> Bool {
        let distance = levenshtein(a, b)
        return distance <= max(2, max(a.count, b.count) / 3)
    }

    static func fold(_ word: String) -> String {
        word.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }

    public static func levenshtein(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + [Int](repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1,
                                 previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }

    private static func reject(_ reason: String, input: [String]) -> Result {
        Result(isValid: false, reason: reason, removed: [], changes: [:], originalWordCount: input.count)
    }
}

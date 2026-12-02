import Foundation

/// Groups the transcribed segments of a dictation into units for the AI
/// editor (ADR 0013): a unit ends where a sentence ends.
///
/// A pause can cut a sentence in two segments ("tengo que comprar leche,
/// huevos..." [pause] "harina, azúcar y cacao."). Edited apart, neither half
/// looks like a list. So a segment that does not end a sentence waits for the
/// next one, and they are edited together.
public struct EditUnits {
    /// A unit is closed anyway beyond this, so the last edit stays short.
    public static let maxWords = 150

    private var pending: [Int] = []
    private var words = 0

    public init() {}

    /// Adds segment `index`. Returns the indices of a finished unit, if this
    /// segment closes one.
    public mutating func add(index: Int, text: String) -> [Int]? {
        pending.append(index)
        words += EditVerifier.words(text).count
        guard Self.closesUnit(text) || words >= Self.maxWords else { return nil }
        return flush()
    }

    /// The dictation ended: whatever is pending is the last unit.
    public mutating func flush() -> [Int]? {
        defer { pending.removeAll(); words = 0 }
        return pending.isEmpty ? nil : pending
    }

    /// Ends a sentence: a period, question or exclamation mark. Not a comma,
    /// a colon (a list may follow) or an ellipsis (the speaker is thinking).
    public static func closesUnit(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'»”)")))
        if trimmed.hasSuffix("...") || trimmed.hasSuffix("…") { return false }
        guard let last = trimmed.last else { return false }
        return ".?!".contains(last)
    }
}

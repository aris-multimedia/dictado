import Foundation

/// Decides what is pasted after the AI editor (ADR 0013): the edit if it passes
/// `EditVerifier`, else its repair (`EditRepair`), else the transcription.
public enum EditGuard {
    public enum Outcome: String, Sendable {
        /// The edit only removed words and changed the format.
        case edited
        /// The edit changed or added words; those were restored or dropped.
        case repaired
        /// Not usable even after repair: the transcription is pasted.
        case unchanged
    }

    /// Shorter texts are pasted as transcribed: a "Vale" or a "Gracias" does
    /// not need an editor, and skipping it saves ~1 s.
    public static let minimumWords = 6

    /// "tecla.." → "tecla." (seen in a real dictation); an ellipsis stays.
    static func tidyPunctuation(_ text: String) -> String {
        text.replacingOccurrences(of: #"(?<!\.)\.\.(?!\.)"#, with: ".", options: .regularExpression)
    }

    public static func shouldEdit(_ text: String) -> Bool {
        EditVerifier.words(text).count >= minimumWords
    }

    public static func safeText(original: String, edited: String,
                                keywords: [String] = []) -> (text: String, outcome: Outcome) {
        let edited = tidyPunctuation(edited.trimmingCharacters(in: .whitespacesAndNewlines))
        if EditVerifier.check(original: original, edited: edited, keywords: keywords).isValid {
            return (edited, .edited)
        }
        let repaired = EditRepair.repair(original: original, edited: edited, keywords: keywords)
        if EditVerifier.check(original: original, edited: repaired, keywords: keywords).isValid {
            return (repaired, .repaired)
        }
        return (original, .unchanged)
    }
}

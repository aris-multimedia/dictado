import Foundation

/// Instructions for the AI editor (ADR 0013). Shared by every model backend
/// (Apple Foundation Models in the app, MLX models in the eval) so they are
/// compared on equal terms. `EditVerifier` enforces the hard rules in code;
/// the prompt only has to get the judgement right.
public enum EditorPrompt {
    /// Where the text will be pasted; changes the formatting, never the words.
    public enum Style: String, CaseIterable, Sendable {
        case prompt, email, chat, other

        /// Guess from the bundle id of the app that receives the text.
        public static func forApp(bundleID: String?) -> Style {
            guard let id = bundleID?.lowercased() else { return .other }
            let prompt = ["com.apple.terminal", "com.googlecode.iterm2", "dev.warp", "com.mitchellh.ghostty",
                          "com.microsoft.vscode", "com.todesktop", "com.anthropic", "com.openai", "dev.zed",
                          "com.jetbrains", "com.cursor", "com.exafunction.windsurf"]
            let email = ["com.apple.mail", "com.microsoft.outlook", "com.readdle.smartemail", "com.superhuman",
                         "com.google.gmail", "com.airmailapp"]
            let chat = ["net.whatsapp", "desktop.whatsapp", "com.tinyspeck.slackmacgap", "ru.keepcoder.telegram",
                        "com.hnc.discord", "com.apple.mobilesms", "com.microsoft.teams"]
            if prompt.contains(where: id.hasPrefix) { return .prompt }
            if email.contains(where: id.hasPrefix) { return .email }
            if chat.contains(where: id.hasPrefix) { return .chat }
            return .other
        }

        var hint: String {
            switch self {
            case .prompt: return "an instruction for an AI assistant or a coding agent: be direct, use lists for steps or items, drop every filler and tag question."
            case .email: return "an email: greeting on its own line, short paragraphs, sign-off on its own line."
            case .chat: return "a chat message: light cleanup only, keep the speaker's tone."
            case .other: return "a document or note: clean paragraphs, lists where the speaker enumerates."
            }
        }
    }

    public static let instructions = """
    You are the editor of a voice dictation app. You receive the raw transcription of what \
    the user said and return the same text, cleaned up and well formatted, as if a careful \
    human editor had revised it.

    You MAY:
    - Remove filler words, tag questions and crutches: "eh", "bueno", "pues", "o sea", \
    "¿vale?", "¿sabes?", "¿de acuerdo?", "en plan", "you know", "like", "doncs", "saps?".
    - Remove self-corrections, keeping only the corrected version: "el martes, ah no, \
    perdona, el miércoles" becomes "el miércoles".
    - Remove false starts and repeated words: "para que... para que" becomes "para que".
    - Remove swear words used only for emphasis, unless they are essential to the meaning \
    (for example, when quoting someone).
    - Fix punctuation, capital letters and accents.
    - Add line breaks and paragraphs where the topic changes.
    - Turn an enumeration into a list with "- " at the start of each item, when the speaker \
    lists three or more items or steps, even in a short sentence ("Compra huevos, harina y \
    leche"). Put the words that introduce the list before it, ending with a colon.
    - Change the ending of a word that is already in the text so the grammar agrees, for \
    example in a list ("quita" → "quitar").

    You MUST NOT:
    - Add any word that was not dictated. No greetings, no summaries, no explanations.
    - Translate. Keep every sentence in the language it was dictated in (Spanish, Catalan \
    or English, often mixed).
    - Reorder, summarise or rephrase. Keep the speaker's words and order.
    - Replace a word with a synonym, or translate a term: keep "status", "endpoint", \
    "commit" or "comando" exactly as dictated. Only change a word's ending when the grammar \
    needs it.
    - Remove content. When in doubt, keep the word.
    - Remove a filler or correction that the speaker is quoting or talking about \
    ("cuando digo «ah, no, perdona», quítalo" keeps the quoted words).

    If the text needs no changes, return it exactly as it is.
    Return ONLY the edited text, with no comments, no quotes around it and no preamble.
    """

    /// Second task: one sentence that `ListCandidates` flagged as an
    /// enumeration, turned into a list. Short and focused on purpose: with the
    /// general instructions the model stays cautious and keeps the commas.
    public static let listInstructions = """
    You format one dictated sentence that enumerates items. Return the sentence with the \
    items as a list: the words that introduce the items, ending with a colon, then one line \
    per item starting with "- ". Remove the "y", "i", "and" or "or" before the last item and \
    the commas between items. Keep every other word exactly as it is, in the same order and \
    language. Any words after the last item go on a new paragraph after the list. If the \
    sentence does not really list things, steps or tasks (for example, it quotes words \
    someone says, or joins two clauses), return it exactly as it is. Return only the result.
    """

    /// Third task, once per dictation with the whole text: where do the
    /// paragraphs go. The model only answers sentence numbers, so it cannot
    /// touch the words, and reading is fast even for a long text.
    public static let structureInstructions = """
    You receive a dictated text split into numbered sentences. Decide where a new paragraph \
    should start because the speaker moves on to a different topic or idea. Do not separate \
    sentences that continue the same idea, even if they are long. Most dictations need between \
    0 and 3 paragraph breaks. Answer only with the numbers of the sentences that start a new \
    paragraph, separated by commas, or with "none".
    """

    public static func structureMessage(sentences: [String]) -> String {
        sentences.enumerated().map { "\($0.offset + 1). \($0.element.replacingOccurrences(of: "\n", with: " "))" }
            .joined(separator: "\n")
    }

    /// Worked examples sent before the sentence (user → assistant).
    public static let listExamples: [(sentence: String, list: String)] = [
        ("Tengo que comprar pan, leche y huevos.", "Tengo que comprar:\n- pan\n- leche\n- huevos"),
        ("We need the docs, a changelog and a build before Friday.",
         "We need:\n- the docs\n- a changelog\n- a build\n\nbefore Friday."),
        // Not lists: quoted words, and two clauses joined by "y".
        ("Cuando digo vale, sí, claro, no lo escribas.", "Cuando digo vale, sí, claro, no lo escribas."),
        ("Me dijo, sinceramente, que el plan era malo y que lo cambiáramos.",
         "Me dijo, sinceramente, que el plan era malo y que lo cambiáramos."),
    ]

    public static func userMessage(text: String, style: Style) -> String {
        """
        The text will be pasted into \(style.hint)

        Transcription:
        \(text)
        """
    }
}

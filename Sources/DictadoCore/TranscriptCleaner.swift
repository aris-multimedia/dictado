import Foundation

/// Cleans raw Whisper output before pasting it.
///
/// Whisper was trained on subtitled video, so on silence or noise it sometimes
/// "hallucinates" typical subtitle lines ("Gracias por ver el vídeo",
/// "Subtítulos realizados por la comunidad de Amara.org"). It also emits
/// bracketed tags like [BLANK_AUDIO] or (música).
public enum TranscriptCleaner {
    /// Known subtitle-style hallucinations, compared after normalization
    /// (lowercase, letters only). Short real phrases like "gracias" or
    /// "thank you" are deliberately NOT here: people do dictate them. Silent
    /// clips are filtered earlier by `AudioGate` instead.
    static let hallucinations: Set<String> = [
        "gracias por ver el video",
        "gracias por ver el vídeo",
        "subtítulos realizados por la comunidad de amaraorg",
        "subtítulos por la comunidad de amaraorg",
        "subtítulos en español de la comunidad de amaraorg",
        "suscríbete al canal",
        "thanks for watching",
        "thank you for watching",
    ]

    public static func clean(_ raw: String) -> String {
        var text = raw
        // Remove tags like [BLANK_AUDIO], [Música], (música), <|endoftext|>.
        for pattern in [#"\[[^\]]*\]"#, #"\((?:música|music|musica|risas|aplausos|silencio)\)"#, #"<\|[^|]*\|>"#] {
            text = text.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        // Collapse whitespace.
        text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if hallucinations.contains(normalize(text)) {
            return ""
        }
        return text
    }

    static func normalize(_ text: String) -> String {
        text.lowercased()
            .unicodeScalars.filter { CharacterSet.letters.union(.whitespaces).contains($0) }
            .reduce(into: "") { $0.unicodeScalars.append($1) }
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}

/// Decides if a recording is worth sending to Whisper at all.
public enum AudioGate {
    /// Shorter than this is an accidental tap.
    public static let minimumSeconds: Double = 0.3
    /// Below this RMS level the clip is treated as silence (Whisper would hallucinate).
    public static let silenceRMS: Float = 0.005

    public static func shouldTranscribe(samples: [Float], sampleRate: Double = 16_000) -> Bool {
        guard Double(samples.count) / sampleRate >= minimumSeconds else { return false }
        return rms(samples) >= silenceRMS
    }

    public static func rms(_ samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        var sum: Float = 0
        for s in samples { sum += s * s }
        return (sum / Float(samples.count)).squareRoot()
    }
}

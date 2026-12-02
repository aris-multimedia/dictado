import DictadoCore
import Foundation

/// Transcribes a dictation while it is being recorded (ADR 0012).
///
/// The microphone feeds samples in order; `SpeechSegmenter` closes a segment at
/// each natural pause and it is transcribed right away in the background, one
/// after another. Whisper runs ~50x faster
/// than speech, so it stays ahead: when the user stops, only the last segment
/// is left, and a 5 minute dictation takes about as long as a short one.
/// Each segment is transcribed on its own, so the language is detected per
/// segment (Spanish, Catalan and English can follow each other).
///
/// With an editor (ADR 0013), each transcribed segment is also cleaned up by
/// the AI editor in a second queue: Whisper works on the Neural Engine and the
/// editor on the GPU, so both run at the same time while the user speaks.
/// Every edit goes through `EditGuard` before it is used.
actor DictationStream {
    /// The AI editor's two tasks: clean up a unit, and turn one enumeration into a list.
    struct Editor: Sendable {
        var edit: @Sendable (String) async throws -> String
        var list: @Sendable (String) async throws -> String
        /// Numbered sentences of the whole dictation → which ones start a paragraph.
        var structure: @Sendable ([String]) async throws -> String
    }

    struct Result: Sendable {
        /// What is pasted (edited when the editor is on).
        var text: String
        /// The transcription before the editor.
        var original: String
        var language: String?
        var segments: Int
        /// Seconds of audio transcribed after the user stopped (the tail).
        var tailSeconds: Double
        var outcomes: [EditGuard.Outcome] = []
    }

    private let transcriber: Transcriber
    private let editor: Editor?
    private let useContext: Bool
    private let paragraphs: Bool

    private var segmenter: SpeechSegmenter
    private var samples: [Float] = []
    private var parts: [TranscriptAssembler.Part] = []
    private var languages: [String] = []
    private var segmentCount = 0
    private var failures = 0
    private var lastError: Error?
    /// The transcription queue: each segment waits for the previous one, so
    /// the context and the final order are always right.
    private var queue: Task<Void, Never>?
    /// The editing queue, one segment after another, behind transcription.
    private var editQueue: Task<Void, Never>?
    private var edited: [Int: TranscriptAssembler.Part] = [:]
    /// Segments are edited in whole sentences (a pause can cut one in two).
    private var units = EditUnits()
    private var outcomes: [EditGuard.Outcome] = []
    private var cancelled = false

    /// `useContext` is off by default: passing the previous text to Whisper
    /// made it translate the next paragraph when the language changed, and did
    /// not improve accuracy in a single language (docs/benchmark.md, ADR 0012).
    init(transcriber: Transcriber, editor: Editor? = nil, useContext: Bool = false,
         paragraphs: Bool = true, segmenter: SpeechSegmenter.Config = .init()) {
        self.transcriber = transcriber
        self.editor = editor
        self.useContext = useContext
        self.paragraphs = paragraphs
        self.segmenter = SpeechSegmenter(config: segmenter)
    }

    /// New audio from the microphone, in recording order.
    func append(_ chunk: [Float]) {
        guard !cancelled else { return }
        samples.append(contentsOf: chunk)
        for segment in segmenter.append(chunk) {
            enqueue(segment)
        }
    }

    /// The user stopped: transcribe what is left and return the whole text.
    func finish() async throws -> Result {
        var tail = 0.0
        if let last = segmenter.finish() {
            tail = Double(last.end - last.start) / 16_000
            enqueue(last)
        }
        await queue?.value
        if let unit = units.flush() { enqueueEdit(unit) }
        await editQueue?.value
        if parts.isEmpty, failures > 0, let lastError { throw lastError }
        let original = TranscriptAssembler.join(parts, paragraphs: paragraphs)
        let final = parts.indices.map { edited[$0] ?? parts[$0] }
        var text = TranscriptAssembler.join(final, paragraphs: paragraphs)
        if let editor, paragraphs, !edited.isEmpty {
            // With the editor, paragraphs are decided reading the whole text,
            // not from pauses (a pause can also be someone thinking).
            let flat = TranscriptAssembler.join(final, paragraphs: false)
            text = await Self.structure(flat, with: editor) ?? text
        }
        return Result(text: text, original: original, language: mostFrequent(languages),
                      segments: segmentCount, tailSeconds: tail, outcomes: outcomes)
    }

    /// Discards everything (Esc). A segment already on the Neural Engine
    /// finishes, but its text is thrown away.
    func cancel() {
        cancelled = true
        samples.removeAll()
        parts.removeAll()
    }

    // MARK: - Queue

    private func enqueue(_ segment: SpeechSegment) {
        segmentCount += 1
        let audio = Array(samples[segment.range])
        let previous = queue
        queue = Task {
            await previous?.value
            await self.transcribe(audio, pauseBefore: segment.pauseBefore)
        }
    }

    private func transcribe(_ audio: [Float], pauseBefore: Double) async {
        // Silence or a stray noise: Whisper would invent a subtitle line.
        guard !cancelled, AudioGate.shouldTranscribe(samples: audio) else { return }
        let context = useContext ? parts.last?.text : nil
        do {
            let output = try await transcriber.transcribe(audio, context: context)
            guard !cancelled else { return }
            let text = TranscriptCleaner.clean(output.text)
            guard !text.isEmpty else { return }
            let part = TranscriptAssembler.Part(text: text, pauseBefore: pauseBefore)
            parts.append(part)
            if let language = output.language { languages.append(language) }
            if editor != nil, let unit = units.add(index: parts.count - 1, text: text) {
                enqueueEdit(unit)
            }
        } catch {
            failures += 1
            lastError = error
        }
    }

    /// Edits a unit (one or more segments forming whole sentences) as one text.
    private func enqueueEdit(_ unit: [Int]) {
        guard let editor, let first = unit.first else { return }
        let text = TranscriptAssembler.join(unit.map { parts[$0] }, paragraphs: false)
        guard EditGuard.shouldEdit(text) else { return }
        let pauseBefore = parts[first].pauseBefore
        let previous = editQueue
        editQueue = Task {
            await previous?.value
            guard !self.cancelled else { return }
            // If the model fails (not loaded, error), the text stays as transcribed.
            guard let safe = await Self.edit(text, with: editor) else { return }
            self.store(edited: safe, unit: unit, pauseBefore: pauseBefore)
        }
    }

    /// One unit through the editor: the edit (checked by `EditGuard`), then
    /// each enumeration again on its own, because a small model misses a list
    /// buried in a long text but gets it right alone. nil if the model failed.
    static func edit(_ text: String, with editor: Editor) async -> (text: String, outcome: EditGuard.Outcome)? {
        guard let output = try? await editor.edit(text) else { return nil }
        var safe = EditGuard.safeText(original: text, edited: output)
        for sentence in ListCandidates.sentences(in: safe.text) {
            guard let listed = try? await editor.list(sentence) else { continue }
            let checked = EditGuard.safeText(original: sentence, edited: listed)
            guard checked.outcome != .unchanged, ListCandidates.isPlausibleList(checked.text),
                  let replaced = ListCandidates.replace(sentence, with: checked.text, in: safe.text) else { continue }
            safe = (TranscriptAssembler.tidyParagraphs(replaced), safe.outcome)
        }
        return safe
    }

    /// Paragraphs for the whole text: the model names the sentences that
    /// start one; `TextStructure` keeps only sensible breaks. nil if short or
    /// if the model failed (the pause-based paragraphs are kept then).
    static func structure(_ text: String, with editor: Editor) async -> String? {
        let sentences = TextStructure.sentences(text)
        guard EditVerifier.words(text).count >= 60, sentences.count >= 3,
              let answer = try? await editor.structure(sentences) else { return nil }
        let layout = TextStructure.paragraphs(sentences, breaks: TextStructure.breakNumbers(from: answer))
        return TextStructure.capitalizeSentenceStarts(layout)
    }

    private func store(edited safe: (text: String, outcome: EditGuard.Outcome), unit: [Int], pauseBefore: Double) {
        guard !cancelled, let first = unit.first else { return }
        outcomes.append(safe.outcome)
        // The whole unit goes in its first segment; the others become empty.
        edited[first] = .init(text: safe.text, pauseBefore: pauseBefore)
        for index in unit.dropFirst() { edited[index] = .init(text: "", pauseBefore: parts[index].pauseBefore) }
    }

    private func mostFrequent(_ values: [String]) -> String? {
        Dictionary(grouping: values, by: { $0 }).max { $0.value.count < $1.value.count }?.key
    }
}

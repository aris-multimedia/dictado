import Foundation
import WhisperKit

/// Wraps WhisperKit: downloads the model the first time, keeps it loaded in
/// memory and transcribes 16 kHz audio buffers.
///
/// Model choice (see docs/benchmark.md and ADR 0004): Whisper large-v3 turbo,
/// compressed to 632 MB for Core ML. It ran at ~620 ms median on an M5 with the
/// same accuracy as the 1.6 GB variant.
actor Transcriber {
    enum Status: Equatable, Sendable {
        case idle
        case downloading(fraction: Double)
        /// First launch: Core ML compiles the model for the Neural Engine (~2 min, once).
        case loading(firstTime: Bool)
        case ready
        case failed(String)
    }

    struct Output: Sendable {
        var text: String
        var language: String?
    }

    static let variant = "large-v3-v20240930_turbo_632MB"
    static let repo = "argmaxinc/whisperkit-coreml"

    /// ~/Library/Application Support/Dictado/WhisperKit
    static var baseFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Dictado/WhisperKit", isDirectory: true)
    }

    static var modelFolder: URL {
        baseFolder.appendingPathComponent("models/\(repo)/openai_whisper-\(variant)", isDirectory: true)
    }

    private var pipe: WhisperKit?
    private var onStatus: (@Sendable (Status) -> Void)?

    func setStatusHandler(_ handler: @escaping @Sendable (Status) -> Void) {
        onStatus = handler
    }

    func load() async {
        guard pipe == nil else { return }
        do {
            let fm = FileManager.default
            let isDownloaded = fm.fileExists(atPath: Self.modelFolder.appendingPathComponent("config.json").path)
            // Core ML caches the compiled model; this marker tells us whether we
            // already went through the slow first compilation on this Mac.
            let compiledMarker = Self.baseFolder.appendingPathComponent(".compiled-\(Self.variant)")
            let firstTime = !fm.fileExists(atPath: compiledMarker.path)

            var folder = Self.modelFolder
            if !isDownloaded {
                report(.downloading(fraction: 0))
                folder = try await WhisperKit.download(
                    variant: Self.variant,
                    downloadBase: Self.baseFolder,
                    from: Self.repo,
                    progressCallback: { [weak self] progress in
                        let fraction = progress.fractionCompleted
                        Task { await self?.report(.downloading(fraction: fraction)) }
                    })
            }

            report(.loading(firstTime: firstTime))
            let config = WhisperKitConfig(
                modelFolder: folder.path,
                tokenizerFolder: Self.baseFolder,
                verbose: false,
                logLevel: .error,
                load: true,
                download: false)
            let pipe = try await WhisperKit(config)
            fm.createFile(atPath: compiledMarker.path, contents: nil)
            // Warm-up: the first inference after loading is ~2x slower (1.4 s vs
            // 0.6 s measured) while the Neural Engine spins up. Pay it now, not
            // on the user's first dictation.
            _ = try? await pipe.transcribe(audioArray: [Float](repeating: 0, count: 16_000))
            self.pipe = pipe
            report(.ready)
        } catch {
            report(.failed(error.localizedDescription))
        }
    }

    /// Transcribes 16 kHz mono audio.
    ///
    /// `context` is the text already transcribed just before this audio (the
    /// previous segment of a streamed dictation). Whisper reads it as "what
    /// was said before", which keeps punctuation, names and the sentence going
    /// across segments (ADR 0012).
    func transcribe(_ samples: [Float], context: String? = nil) async throws -> Output {
        guard let pipe else { throw TranscriberError.notReady }
        var prompt: [Int]?
        if let context { prompt = promptTokens(for: context, tokenizer: pipe.tokenizer) }
        let options = DecodingOptions(
            task: .transcribe,
            language: nil,              // auto-detect: Spanish, Catalan and English mixed
            temperature: 0,
            usePrefillPrompt: prompt != nil,
            detectLanguage: true,
            skipSpecialTokens: true,
            withoutTimestamps: true,
            promptTokens: prompt,
            chunkingStrategy: .vad)     // long audio is split at pauses
        let results = try await pipe.transcribe(audioArray: samples, decodeOptions: options)
        let text = results.map { $0.text }.joined(separator: " ")
        return Output(text: text, language: results.first?.language)
    }

    /// The last words of the previous text, as Whisper prompt tokens. Kept
    /// short: a long prompt makes Whisper more likely to repeat it.
    private func promptTokens(for context: String, tokenizer: WhisperTokenizer?) -> [Int]? {
        let trimmed = context.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let tokenizer, !trimmed.isEmpty else { return nil }
        let tokens = tokenizer.encode(text: " " + String(trimmed.suffix(400)))
            .filter { $0 < tokenizer.specialTokens.specialTokenBegin }
        return tokens.isEmpty ? nil : Array(tokens.suffix(Self.maxPromptTokens))
    }

    static let maxPromptTokens = 96

    private func report(_ status: Status) {
        onStatus?(status)
    }

    enum TranscriberError: LocalizedError {
        case notReady
        var errorDescription: String? { "El modelo todavía se está preparando." }
    }
}

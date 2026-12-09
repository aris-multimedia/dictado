import DictadoCore
import Foundation
import HuggingFace
import MLX
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers
import os

/// The AI editor: Qwen3.5-4B (4-bit) running on the GPU with MLX, while
/// Whisper uses the Neural Engine (ADR 0013). Chosen on bench/editor: the best
/// at removing fillers and corrections without inventing, and it keeps Catalan.
///
/// - Downloaded once (~3 GB) to ~/Library/Application Support/Dictado/LLM.
/// - Loaded when a dictation starts and released after a few idle minutes, so
///   the ~3 GB of memory are only taken while dictating.
/// - Releasing also gives the GPU memory back to macOS: MLX keeps freed
///   buffers in its own cache for reuse, so dropping the model alone left
///   ~2.4 GB taken until the app quit (fixed in 0.2.2, docs/incidencias/0002).
actor MLXEditor {
    enum Status: Equatable, Sendable {
        case notDownloaded
        case downloading(fraction: Double)
        case loading
        case ready
        case idle            // downloaded, not in memory
        case failed(String)
    }

    static let modelID = "mlx-community/Qwen3.5-4B-4bit"
    /// Memory (~3.6 GB) is released after this long without dictating.
    static let idleUnload: Duration = .seconds(120)

    static var cacheFolder: URL {
        // DICTADO_LLM_DIR: only for testing the first download in a clean folder.
        if let override = ProcessInfo.processInfo.environment["DICTADO_LLM_DIR"], !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Dictado/LLM", isDirectory: true)
    }

    /// The downloaded weights (HubCache layout: models--org--name/snapshots/<rev>/), if any.
    static var localSnapshot: URL? {
        let snapshots = cacheFolder.appendingPathComponent("models--mlx-community--Qwen3.5-4B-4bit/snapshots")
        guard let revisions = try? FileManager.default.contentsOfDirectory(atPath: snapshots.path) else { return nil }
        return revisions.lazy
            .map { snapshots.appendingPathComponent($0, isDirectory: true) }
            .first { FileManager.default.fileExists(atPath: $0.appendingPathComponent("model.safetensors").path) }
    }

    static var isDownloaded: Bool { localSnapshot != nil }

    private var container: ModelContainer?
    private var loading: Task<ModelContainer, Error>?
    private var unload: Task<Void, Never>?
    private var onStatus: (@Sendable (Status) -> Void)?
    private let log = Logger(subsystem: "dev.dictado.mac", category: "editor")
    /// MLX's own cache limit, restored while the model is loaded.
    private static let loadedCacheLimit = Memory.cacheLimit

    func setStatusHandler(_ handler: @escaping @Sendable (Status) -> Void) {
        onStatus = handler
        handler(container != nil ? .ready : (Self.isDownloaded ? .idle : .notDownloaded))
    }

    /// Downloads (first time) and loads the model. Safe to call repeatedly:
    /// a dictation calls it when it starts, so loading overlaps with speaking.
    @discardableResult
    func prepare() async throws -> ModelContainer {
        unload?.cancel()
        if let container { return container }
        Memory.cacheLimit = Self.loadedCacheLimit   // fast reuse while dictating
        if let loading { return try await loading.value }
        let task = Task { () throws -> ModelContainer in
            // Already downloaded: load from disk, no network at all (dictation
            // works offline and nothing is sent anywhere).
            if let snapshot = Self.localSnapshot {
                report(.loading)
                return try await LLMModelFactory.shared.loadContainer(
                    from: snapshot, using: #huggingFaceTokenizerLoader())
            }
            report(.downloading(fraction: 0))
            let hub = HubClient(cache: HubCache(cacheDirectory: Self.cacheFolder))
            let container = try await LLMModelFactory.shared.loadContainer(
                from: #hubDownloader(hub),
                using: #huggingFaceTokenizerLoader(),
                configuration: ModelConfiguration(id: Self.modelID),
                progress: .download { [weak self] progress in
                    let fraction = progress.fractionCompleted
                    Task { await self?.report(fraction < 1 ? .downloading(fraction: fraction) : .loading) }
                })
            return container
        }
        loading = task
        do {
            let container = try await task.value
            self.container = container
            loading = nil
            report(.ready)
            return container
        } catch {
            loading = nil
            report(.failed(error.localizedDescription))
            throw error
        }
    }

    /// Edits one piece of a dictation. Throws if the model is not available;
    /// the caller then keeps the transcription as it is.
    func edit(_ text: String, style: EditorPrompt.Style) async throws -> String {
        let container = try await prepare()
        defer { scheduleUnload() }
        let words = text.split(whereSeparator: \.isWhitespace).count
        let session = ChatSession(
            container,
            instructions: EditorPrompt.instructions,
            generateParameters: GenerateParameters(maxTokens: words * 3 + 64, temperature: 0),
            additionalContext: ["enable_thinking": false])   // an edit needs no reasoning
        let output = try await session.respond(to: EditorPrompt.userMessage(text: text, style: style))
        return output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Turns one enumeration into a list, with its own short instructions and
    /// two examples (the general ones make the model keep the commas).
    func makeList(_ sentence: String) async throws -> String {
        let container = try await prepare()
        defer { scheduleUnload() }
        let words = sentence.split(whereSeparator: \.isWhitespace).count
        let session = ChatSession(
            container,
            instructions: EditorPrompt.listInstructions,
            generateParameters: GenerateParameters(maxTokens: words * 3 + 32, temperature: 0),
            additionalContext: ["enable_thinking": false])
        var messages: [Chat.Message] = []
        for example in EditorPrompt.listExamples {
            messages.append(.user(example.sentence))
            messages.append(.assistant(example.list))
        }
        messages.append(.user(sentence))
        return try await session.respond(to: messages).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Which sentences start a paragraph, reading the whole dictation. The
    /// answer is a few numbers, so it takes about the time to read the text.
    func paragraphBreaks(_ sentences: [String]) async throws -> String {
        let container = try await prepare()
        defer { scheduleUnload() }
        let session = ChatSession(
            container,
            instructions: EditorPrompt.structureInstructions,
            generateParameters: GenerateParameters(maxTokens: 24, temperature: 0),
            additionalContext: ["enable_thinking": false])
        return try await session.respond(to: EditorPrompt.structureMessage(sentences: sentences))
    }

    /// Frees the ~3 GB after a while without dictating.
    func scheduleUnload() {
        unload?.cancel()
        unload = Task { [weak self] in
            try? await Task.sleep(for: Self.idleUnload)
            guard !Task.isCancelled else { return }
            await self?.releaseIfIdle()
        }
    }

    private func releaseIfIdle() {
        guard loading == nil else { return }
        container = nil
        freeGPUMemory(reason: "idle")
        report(.idle)
    }

    /// Frees the memory now (editor turned off, or before deleting the model).
    func release() {
        unload?.cancel()
        loading?.cancel()
        loading = nil
        container = nil
        freeGPUMemory(reason: "turned off")
        report(Self.isDownloaded ? .idle : .notDownloaded)
    }

    /// Hands the model's GPU buffers back to macOS. Dropping the container
    /// frees the weights inside MLX, but MLX moves freed buffers to its cache
    /// and only returns them to the system when the cache is over its limit.
    /// The last reference to the weights can go a moment after this runs (an
    /// edit in flight, a task inside the library), so clearing the cache once
    /// is not enough: with the limit at 0, every buffer freed from now on goes
    /// straight back to macOS. prepare() restores the limit.
    private func freeGPUMemory(reason: String) {
        _ = Self.loadedCacheLimit   // read MLX's default before changing it
        let before = Memory.cacheMemory
        Memory.cacheLimit = 0
        Memory.clearCache()
        let mb = { (bytes: Int) in bytes / 1_048_576 }
        log.info("Editor released (\(reason, privacy: .public)): cache \(mb(before)) MB → \(mb(Memory.cacheMemory)) MB, active \(mb(Memory.activeMemory)) MB")
    }

    /// Deletes the downloaded model (~3 GB) from disk.
    func deleteModel() throws {
        release()
        if FileManager.default.fileExists(atPath: Self.cacheFolder.path) {
            try FileManager.default.removeItem(at: Self.cacheFolder)
        }
        report(.notDownloaded)
    }

    private func report(_ status: Status) {
        onStatus?(status)
    }
}

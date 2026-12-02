import AppKit
import DictadoCore
import os
import ServiceManagement

/// Orchestrates the whole flow:
/// hotkey → record → transcribe → clean → paste → save to history.
@MainActor
final class AppController: ObservableObject {
    enum Phase: Equatable {
        case idle
        case recording(RecordingMode?)   // nil while still tentative
        case transcribing
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var modelStatus: Transcriber.Status = .idle
    @Published private(set) var microphoneGranted = Permissions.microphoneGranted
    @Published private(set) var accessibilityGranted = Permissions.accessibilityGranted
    @Published private(set) var lastLatencyMs: Int?
    /// The AI editor's model (ADR 0013): not downloaded, downloading, ready…
    @Published private(set) var editorStatus: MLXEditor.Status =
        MLXEditor.isDownloaded ? .idle : .notDownloaded
    /// Bumped after every saved dictation so the history window reloads.
    @Published private(set) var historyVersion = 0

    let history: HistoryStore?
    let pill = RecordingPanelController()

    private var machine = HotkeyStateMachine(holdThreshold: 0.3)
    private let monitor = HotkeyMonitor()
    private let recorder = AudioRecorder()
    private let transcriber = Transcriber()
    let editor = MLXEditor()
    private var tickTimer: Timer?
    private var permissionTimer: Timer?
    private var recordingStartedAt: Date?
    private var targetApp: NSRunningApplication?
    /// The dictation being transcribed while it is recorded (ADR 0012).
    private var stream: DictationStream?
    private var feed: Task<Void, Never>?
    private var feedContinuation: AsyncStream<[Float]>.Continuation?
    private let log = Logger(subsystem: "dev.dictado.mac", category: "app")

    /// Safety net: a forgotten hands-free recording stops by itself.
    private let maxRecordingSeconds: TimeInterval = 600

    nonisolated static var historyURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Dictado/history.sqlite")
    }

    /// `historyURL: nil` keeps the history in memory (used to render the
    /// portfolio images with demo data, never the user's real history).
    init(historyURL: URL? = AppController.historyURL) {
        do {
            history = try HistoryStore(url: historyURL)
        } catch {
            history = nil
            Logger(subsystem: "dev.dictado.mac", category: "app")
                .error("Could not open history: \(error.localizedDescription, privacy: .public)")
        }

        monitor.onEvent = { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) ?? false }
        }
        recorder.onLevel = { [weak self] level in
            Task { @MainActor in self?.pill.model.push(level: level) }
        }
        pill.onFinish = { [weak self] in self?.finishFromUI() }
        pill.onCancel = { [weak self] in self?.cancelFromUI() }
    }

    func start() {
        Task {
            await transcriber.setStatusHandler { [weak self] status in
                Task { @MainActor in self?.modelStatus = status }
            }
            await transcriber.load()
        }
        Task {
            await editor.setStatusHandler { [weak self] status in
                Task { @MainActor in self?.editorStatus = status }
            }
        }
        Task {
            microphoneGranted = await Permissions.requestMicrophone()
        }
        if !Permissions.accessibilityGranted {
            Permissions.promptAccessibility()
        }
        startMonitorWhenTrusted()
        enableLaunchAtLoginOnFirstRun()
    }

    /// Dictation is only useful if it is always there: open at login by
    /// default. Done once, so if the user turns it off in the menu it stays off.
    private func enableLaunchAtLoginOnFirstRun() {
        let key = "didSetUpLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        do {
            try SMAppService.mainApp.register()
        } catch {
            log.error("Could not enable launch at login: \(error.localizedDescription, privacy: .public)")
        }
    }

    var isReady: Bool { modelStatus == .ready }

    /// Puts the controller in the "everything ready" state without loading the
    /// model or asking for permissions. Only for `--render-assets`.
    func simulateReadyForRendering() {
        modelStatus = .ready
        accessibilityGranted = true
        microphoneGranted = true
        lastLatencyMs = 640
    }

    // MARK: - Permissions

    /// The event tap can only be created once Accessibility is granted, and macOS
    /// does not notify that change: poll every 2 s until it is.
    private func startMonitorWhenTrusted() {
        if tryStartMonitor() { return }
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                self.microphoneGranted = Permissions.microphoneGranted
                if self.tryStartMonitor() { timer.invalidate() }
            }
        }
    }

    private func tryStartMonitor() -> Bool {
        accessibilityGranted = Permissions.accessibilityGranted
        guard accessibilityGranted else { return false }
        return monitor.start()
    }

    // MARK: - Hotkey

    private func handle(_ event: HotkeyEvent) -> Bool {
        let output = machine.handle(event, now: Date())
        for action in output.actions {
            perform(action)
        }
        return output.consumeEvent
    }

    private func perform(_ action: HotkeyAction) {
        switch action {
        case .beginCapture:
            beginCapture()
        case .confirm(let mode):
            phase = .recording(mode)
            pill.showRecording(mode: mode)
        case .finish:
            finish()
        case .cancel:
            cancel()
        }
    }

    private func beginCapture() {
        guard isReady else {
            machine.reset(triggerStillHeld: true)
            pill.showMessage(statusMessage(for: modelStatus) ?? "El modelo no está listo", symbol: "hourglass")
            return
        }
        guard microphoneGranted else {
            machine.reset(triggerStillHeld: true)
            pill.showMessage("Falta el permiso de micrófono", symbol: "mic.slash")
            return
        }
        do {
            targetApp = NSWorkspace.shared.frontmostApplication
            startStream()
            try recorder.start()
            recordingStartedAt = Date()
            phase = .recording(nil)
            startTicking()
        } catch {
            stopStream(cancel: true)
            machine.reset(triggerStillHeld: true)
            pill.showMessage(error.localizedDescription, symbol: "exclamationmark.triangle")
        }
    }

    /// Opens a new streamed transcription and routes the microphone to it.
    /// The audio thread pushes blocks into an AsyncStream, which keeps them in
    /// order; a single task hands them to the stream actor.
    private func startStream() {
        // AI editor: only if it is on and downloaded (never a surprise 3 GB
        // download mid-dictation). The model loads while the user speaks.
        var edit: DictationStream.Editor?
        if editingEnabled, MLXEditor.isDownloaded {
            let style = EditorPrompt.Style.forApp(bundleID: targetApp?.bundleIdentifier)
            let editor = self.editor
            edit = DictationStream.Editor(
                edit: { text in
                    // Per unit: clean-up and lists only; paragraphs come later
                    // from the structure pass over the whole text.
                    TextStructure.cleanUnitEdit(try await editor.edit(text, style: style), keepLayout: style == .email)
                },
                list: { sentence in try await editor.makeList(sentence) },
                structure: { sentences in try await editor.paragraphBreaks(sentences) })
            Task { try? await editor.prepare() }
        }
        let stream = DictationStream(
            transcriber: transcriber,
            editor: edit,
            paragraphs: UserDefaults.standard.object(forKey: Self.paragraphsKey) as? Bool ?? true)
        let (blocks, continuation) = AsyncStream.makeStream(of: [Float].self, bufferingPolicy: .unbounded)
        recorder.onSamples = { continuation.yield($0) }
        feed = Task {
            for await block in blocks { await stream.append(block) }
        }
        feedContinuation = continuation
        self.stream = stream
    }

    /// Stops routing audio. With `cancel`, the dictation is discarded.
    private func stopStream(cancel: Bool) {
        feedContinuation?.finish()
        feedContinuation = nil
        recorder.onSamples = nil
        if cancel, let stream {
            feed?.cancel()
            Task { await stream.cancel() }
            self.stream = nil
            feed = nil
        }
    }

    /// Settings ▸ Separar en párrafos.
    static let paragraphsKey = "paragraphBreaks"
    /// Settings ▸ Limpieza con IA.
    static let editingKey = "aiEditing"

    var editingEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.editingKey) as? Bool ?? true
    }

    /// Settings ▸ Descargar: fetches the editor model (~3 GB) and loads it.
    func downloadEditor() {
        UserDefaults.standard.set(true, forKey: Self.editingKey)
        Task { try? await editor.prepare() }
    }

    /// Settings or menu bar ▸ Limpieza con IA. Turning it off frees the
    /// ~3.6 GB of memory right away; turning it on loads nothing until the
    /// next dictation.
    func setEditing(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.editingKey)
        if !enabled { Task { await editor.release() } }
    }

    /// Settings ▸ Borrar el modelo: frees the 3 GB on disk.
    func deleteEditorModel() {
        Task {
            do {
                try await editor.deleteModel()
            } catch {
                log.error("Could not delete the editor model: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func startTicking() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    private func tick() {
        guard let started = recordingStartedAt else { return }
        let elapsed = Date().timeIntervalSince(started)
        pill.model.elapsed = elapsed
        if elapsed >= maxRecordingSeconds {
            machine.reset()
            finish()
            return
        }
        for action in machine.handle(.tick, now: Date()).actions {
            perform(action)
        }
    }

    private func stopRecording() -> [Float] {
        tickTimer?.invalidate()
        tickTimer = nil
        recordingStartedAt = nil
        return recorder.stop()
    }

    private func cancel() {
        _ = stopRecording()
        stopStream(cancel: true)
        phase = .idle
        pill.hide()
    }

    private func finishFromUI() {
        guard machine.isRecording else { return }
        machine.reset()
        finish()
    }

    private func cancelFromUI() {
        guard machine.isRecording else { return }
        machine.reset()
        cancel()
    }

    // MARK: - Transcription

    private func finish() {
        let samples = stopRecording()
        let stoppedAt = Date()
        let audioSeconds = Double(samples.count) / 16_000
        let app = targetApp
        stopStream(cancel: false)
        let stream = self.stream
        let feed = self.feed
        self.stream = nil
        self.feed = nil

        guard let stream, AudioGate.shouldTranscribe(samples: samples) else {
            if let stream { Task { await stream.cancel() } }
            phase = .idle
            pill.showMessage("No se ha detectado voz", symbol: "waveform.slash")
            return
        }

        phase = .transcribing
        pill.showTranscribing()

        Task {
            do {
                // Most of the dictation is already transcribed: wait for the
                // last audio blocks to reach the stream, then for the tail.
                await feed?.value
                let output = try await stream.finish()
                let text = output.text
                let latencyMs = Int(Date().timeIntervalSince(stoppedAt) * 1000)
                lastLatencyMs = latencyMs

                guard !text.isEmpty else {
                    phase = .idle
                    pill.showMessage("No se ha detectado voz", symbol: "waveform.slash")
                    return
                }

                Paster.paste(text)
                phase = .idle
                pill.showDone()
                save(Dictation(text: text, audioSeconds: audioSeconds, latencyMs: latencyMs,
                               appName: app?.localizedName, appBundleID: app?.bundleIdentifier,
                               language: output.language,
                               originalText: output.original != text ? output.original : nil))
                log.info("Dictation: \(audioSeconds, format: .fixed(precision: 1)) s audio, \(output.segments) segments, tail \(output.tailSeconds, format: .fixed(precision: 1)) s, edits \(output.outcomes.map(\.rawValue).joined(separator: ","), privacy: .public), \(latencyMs) ms")
            } catch {
                phase = .idle
                pill.showMessage(error.localizedDescription, symbol: "exclamationmark.triangle")
            }
        }
    }

    /// Deletes every dictation on this Mac (Settings ▸ Borrar historial).
    func deleteAllHistory() {
        do {
            try history?.deleteAll()
            historyVersion += 1
        } catch {
            log.error("Could not delete history: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func save(_ dictation: Dictation) {
        guard let history else { return }
        do {
            try history.insert(dictation)
            historyVersion += 1
        } catch {
            log.error("Could not save dictation: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Status text

    func statusMessage(for status: Transcriber.Status) -> String? {
        switch status {
        case .idle: return "Iniciando…"
        case .downloading(let fraction): return "Descargando modelo… \(Int(fraction * 100)) %"
        case .loading(let firstTime):
            return firstTime ? "Preparando el modelo (solo la primera vez, ~2 min)…" : "Cargando modelo…"
        case .ready: return nil
        case .failed(let message): return "Error con el modelo: \(message)"
        }
    }
}

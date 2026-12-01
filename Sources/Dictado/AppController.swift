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
    /// Bumped after every saved dictation so the history window reloads.
    @Published private(set) var historyVersion = 0

    let history: HistoryStore?
    let pill = RecordingPanelController()

    private var machine = HotkeyStateMachine(holdThreshold: 0.3)
    private let monitor = HotkeyMonitor()
    private let recorder = AudioRecorder()
    private let transcriber = Transcriber()
    private var tickTimer: Timer?
    private var permissionTimer: Timer?
    private var recordingStartedAt: Date?
    private var targetApp: NSRunningApplication?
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
            try recorder.start()
            recordingStartedAt = Date()
            phase = .recording(nil)
            startTicking()
        } catch {
            machine.reset(triggerStillHeld: true)
            pill.showMessage(error.localizedDescription, symbol: "exclamationmark.triangle")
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

        guard AudioGate.shouldTranscribe(samples: samples) else {
            phase = .idle
            pill.showMessage("No se ha detectado voz", symbol: "waveform.slash")
            return
        }

        phase = .transcribing
        pill.showTranscribing()

        Task {
            do {
                let output = try await transcriber.transcribe(samples)
                let text = TranscriptCleaner.clean(output.text)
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
                               language: output.language))
                log.info("Dictation: \(audioSeconds, format: .fixed(precision: 1)) s audio, \(latencyMs) ms")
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

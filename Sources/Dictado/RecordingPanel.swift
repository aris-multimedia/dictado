import AppKit
import OSLog
import DictadoCore
import SwiftUI

/// Floating pill at the bottom of the screen that shows the recording state.
/// It is a non-activating panel: clicking it never steals focus from the app
/// where the text will be pasted.
///
/// The panel itself has a fixed size and is transparent; the visible pill is a
/// SwiftUI view inside it, so it can grow, shrink and fade with animations
/// without resizing the window.
@MainActor
final class RecordingPanelController {
    let model = PillModel()
    var onFinish: (() -> Void)?
    var onCancel: (() -> Void)?

    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private let log = Logger(subsystem: "dev.dictado.mac", category: "pill")

    static let panelSize = NSSize(width: 380, height: 84)

    init() {
        // After sleep or a display change macOS renews the Spaces, and a panel
        // created earlier can stay attached to the old ones: AppKit still
        // reports it as visible, but it is on no Space the user is looking
        // at (v0.2.1, docs/incidencias/0001). Throwing the panel away on these
        // events and building a fresh one on the next dictation is what
        // restarting the app used to fix by hand.
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.activeSpaceDidChangeNotification] {
            observe(workspace, name)
        }
        observe(.default, NSApplication.didChangeScreenParametersNotification)
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated { self?.resetPanel(reason: note.name.rawValue) }
        }
        observers.append((center, token))
    }

    /// Drops the panel unless it is in use; the next `show` builds a new one.
    private func resetPanel(reason: String) {
        guard panel != nil, !wantsVisible else { return }
        log.info("pill reset (\(reason, privacy: .public))")
        discardPanel()
    }

    private func discardPanel() {
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
    }

    func showRecording(mode: RecordingMode) {
        model.elapsed = 0
        model.resetLevels()
        model.content = .recording(mode)
        show(newDictation: true)
    }

    func showTranscribing() {
        model.content = .transcribing
        show()
    }

    /// Short confirmation after pasting, then the pill disappears.
    func showDone() {
        model.content = .done
        show(autoHideAfter: 0.7)
    }

    func showMessage(_ text: String, symbol: String) {
        model.content = .message(text, symbol: symbol)
        show(autoHideAfter: 2.2)
    }

    /// Animates the pill out, then removes the panel from the screen.
    func hide() {
        hideWorkItem?.cancel()
        wantsVisible = false
        model.visible = false
        let item = DispatchWorkItem { [weak self] in
            guard let self, !self.wantsVisible else { return }
            self.panel?.orderOut(nil)
        }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
    }

    /// Whether the pill should be on screen. `model.visible` follows it one
    /// run loop turn later (for the animation), so a `hide` that arrives in
    /// between must not be undone by the pending update.
    private var wantsVisible = false

    private func show(newDictation: Bool = false, autoHideAfter seconds: TimeInterval? = nil) {
        hideWorkItem?.cancel()
        // Every new dictation places the pill again on the screen and Space
        // the user is looking at. Neither `isVisible` nor `model.visible` is
        // trusted for this: after sleep both can be true for a panel that is
        // on no visible Space.
        if newDictation || !wantsVisible {
            place()
        }
        wantsVisible = true
        if !model.visible {
            // Next run loop turn, so SwiftUI sees the change and runs the
            // insertion animation instead of drawing the pill already in place.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.wantsVisible else { return }
                self.model.visible = true
            }
        }

        if let seconds {
            let item = DispatchWorkItem { [weak self] in self?.hide() }
            hideWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
        }
    }

    /// Puts the panel at the bottom of the current screen and in front. If it
    /// still is not on the active Space, it is a stale panel: build a new one.
    private func place() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        position(panel)
        panel.orderFrontRegardless()
        if !panel.isOnActiveSpace {
            log.info("pill was not on the active Space; rebuilding it")
            discardPanel()
            let fresh = makePanel()
            self.panel = fresh
            position(fresh)
            fresh.orderFrontRegardless()
        }
        let shown = self.panel
        log.info("pill shown: onActiveSpace=\(shown?.isOnActiveSpace ?? false), screen=\(shown?.screen?.localizedName ?? "none", privacy: .public)")
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.panelSize),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false          // the pill draws its own soft shadow
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true

        let view = PillContainer(model: model,
                                 onFinish: { [weak self] in self?.onFinish?() },
                                 onCancel: { [weak self] in self?.onCancel?() })
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: Self.panelSize)
        panel.contentView = hosting
        return panel
    }

    /// Bottom centre of the screen that has the mouse, just above the Dock.
    private func position(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2, y: visible.minY + 12))
    }
}

// MARK: - Model

@MainActor
final class PillModel: ObservableObject {
    enum Content: Equatable {
        case recording(RecordingMode)
        case transcribing
        case done
        case message(String, symbol: String)
    }

    static let historyLength = 9

    @Published var content: Content = .transcribing
    @Published var visible = false
    @Published var elapsed: TimeInterval = 0
    /// Recent microphone levels, 0…1, oldest first.
    @Published private(set) var levels = [CGFloat](repeating: 0, count: PillModel.historyLength)

    private var pending: [Float] = []
    private var lastPush = Date.distantPast

    init(content: Content = .transcribing, visible: Bool = false, levels: [CGFloat]? = nil) {
        self.content = content
        self.visible = visible
        if let levels { self.levels = levels }
    }

    /// Called ~45 times per second with the RMS of the last audio chunk.
    /// Averaged into one new bar every 45 ms so the waveform flows at a
    /// readable speed.
    func push(level: Float) {
        pending.append(level)
        let now = Date()
        guard now.timeIntervalSince(lastPush) >= 0.045 else { return }
        let average = pending.reduce(0, +) / Float(pending.count)
        pending.removeAll(keepingCapacity: true)
        lastPush = now
        levels.removeFirst()
        levels.append(Self.normalize(average))
    }

    func resetLevels() {
        pending.removeAll()
        levels = [CGFloat](repeating: 0, count: Self.historyLength)
    }

    /// Speech RMS is roughly 0.005–0.2; map it to 0…1 on a log curve so quiet
    /// speech still moves the bars.
    static func normalize(_ level: Float) -> CGFloat {
        CGFloat(min(1, max(0, (log10(Double(max(level, 0.0001))) + 2.3) / 1.6)))
    }
}

// MARK: - Views

/// Full panel area. Places the pill at the bottom and animates it in and out.
struct PillContainer: View {
    @ObservedObject var model: PillModel
    var onFinish: () -> Void = {}
    var onCancel: () -> Void = {}

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear
            if model.visible {
                PillView(model: model, onFinish: onFinish, onCancel: onCancel)
                    .padding(.bottom, 14)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.4, anchor: .bottom)
                            .combined(with: .opacity)
                            .combined(with: .offset(y: 10)),
                        removal: .scale(scale: 0.7, anchor: .bottom)
                            .combined(with: .opacity)))
            }
        }
        .frame(width: RecordingPanelController.panelSize.width,
               height: RecordingPanelController.panelSize.height)
        .animation(.spring(response: 0.34, dampingFraction: 0.72), value: model.visible)
    }
}

/// The black capsule. Its width follows its content with a spring, so moving
/// from "recording" to "transcribing" morphs instead of jumping.
struct PillView: View {
    @ObservedObject var model: PillModel
    var onFinish: () -> Void = {}
    var onCancel: () -> Void = {}

    static let height: CGFloat = 36

    var body: some View {
        content
            .id(kind)
            .transition(.opacity.combined(with: .scale(scale: 0.85)))
            .frame(height: Self.height)
            .background(
                Capsule()
                    .fill(Color(white: 0.06).opacity(0.94))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.13), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.28), radius: 10, y: 4))
            .foregroundStyle(.white)
            .animation(.spring(response: 0.32, dampingFraction: 0.8), value: kind)
            .fixedSize()
    }

    /// Changes only when the layout changes, not on every timer tick.
    private var kind: String {
        switch model.content {
        case .recording(let mode): return "recording-\(mode)"
        case .transcribing: return "transcribing"
        case .done: return "done"
        case .message(let text, _): return "message-\(text)"
        }
    }

    @ViewBuilder private var content: some View {
        switch model.content {
        case .recording(.pushToTalk):
            Waveform(levels: model.levels)
                .padding(.horizontal, 16)

        case .recording(.handsFree):
            // Same order as most dictation tools: discard on the left,
            // confirm on the right, where the eye ends.
            HStack(spacing: 10) {
                PillButton(symbol: "xmark", style: .secondary, help: "Descartar (Esc)", action: onCancel)
                Waveform(levels: model.levels)
                Text(Self.timeString(model.elapsed))
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(minWidth: 28)
                PillButton(symbol: "checkmark", style: .primary, help: "Terminar y pegar (⌥ derecho)", action: onFinish)
            }
            .padding(.horizontal, 5)

        case .transcribing:
            HStack(spacing: 9) {
                ThinkingDots()
                Text("Transcribiendo")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.leading, 15)
            .padding(.trailing, 17)

        case .done:
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .padding(.horizontal, 20)

        case .message(let text, let symbol):
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Text(text)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
        }
    }

    static func timeString(_ t: TimeInterval) -> String {
        let s = Int(t)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Mirrored waveform: the newest level is in the centre and older ones flow
/// outwards to both sides, so speaking makes the pill "breathe" from the middle.
struct Waveform: View {
    let levels: [CGFloat]   // oldest first

    private let barWidth: CGFloat = 3
    private let spacing: CGFloat = 2.5
    private let minHeight: CGFloat = 3
    private let maxHeight: CGFloat = 20

    var body: some View {
        let n = levels.count
        HStack(spacing: spacing) {
            ForEach(0..<(2 * n - 1), id: \.self) { i in
                let distance = abs(i - (n - 1))          // 0 at the centre
                let level = levels[n - 1 - distance]     // newest at the centre
                let envelope = 1 - 0.45 * CGFloat(distance) / CGFloat(n)
                Capsule()
                    .fill(Color.white.opacity(0.55 + 0.45 * envelope))
                    .frame(width: barWidth,
                           height: minHeight + (maxHeight - minHeight) * level * envelope)
            }
        }
        .frame(height: maxHeight)
        .animation(.easeOut(duration: 0.09), value: levels)
    }
}

/// Three dots pulsing in sequence while the model works.
struct ThinkingDots: View {
    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { i in
                    let phase = (sin((t * 2 * .pi / 1.1) - Double(i) * 0.9) + 1) / 2
                    Circle()
                        .fill(Color.white)
                        .frame(width: 5, height: 5)
                        .opacity(0.35 + 0.65 * phase)
                        .scaleEffect(0.75 + 0.35 * phase)
                }
            }
        }
        .frame(width: 23, height: 8)
    }
}

struct PillButton: View {
    enum Style { case primary, secondary }

    let symbol: String
    let style: Style
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(style == .primary ? Color.black : Color.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(style == .primary
                    ? Color.white
                    : Color.white.opacity(hovering ? 0.26 : 0.16)))
                .scaleEffect(hovering ? 1.08 : 1)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

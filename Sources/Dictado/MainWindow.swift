import AppKit
import ServiceManagement
import SwiftUI

/// Sections of the main window, listed in the sidebar.
enum MainSection: String, CaseIterable, Identifiable {
    case dictations, howTo, settings, about
    var id: String { rawValue }

    var title: String {
        switch self {
        case .dictations: return "Dictados"
        case .howTo: return "Cómo funciona"
        case .settings: return "Ajustes"
        case .about: return "Acerca de"
        }
    }

    var symbol: String {
        switch self {
        case .dictations: return "waveform"
        case .howTo: return "lightbulb"
        case .settings: return "gearshape"
        case .about: return "info.circle"
        }
    }
}

@MainActor
final class MainWindowModel: ObservableObject {
    @Published var section: MainSection? = .dictations
    /// Text in the toolbar search field; it filters the history.
    @Published var search = ""
}

/// The app's main window: a sidebar (Liquid Glass on macOS 26) with the
/// dictation history, how it works, settings and about.
///
/// Dictado lives in the menu bar, but opening it from Finder, Launchpad or
/// Spotlight must show *something*; otherwise it looks like it did not start.
/// While this window is open the app also shows in the Dock and in ⌘-Tab.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    static let shared = MainWindowController()

    private var window: NSWindow?
    private let model = MainWindowModel()

    func show(controller: AppController, section: MainSection? = nil) {
        if let section { model.section = section }
        let window = self.window ?? Self.makeWindow(controller: controller, model: model)
        window.delegate = self
        self.window = window
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // Don't start with the cursor in the search field (⌘F puts it there).
        DispatchQueue.main.async { window.makeFirstResponder(nil) }
    }

    static func makeWindow(controller: AppController, model: MainWindowModel? = nil) -> NSWindow {
        let hosting = NSHostingController(rootView: MainView(controller: controller, model: model ?? MainWindowModel()))
        hosting.sceneBridgingOptions = [.toolbars]
        let window = NSWindow(contentViewController: hosting)
        window.title = "Dictado"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden          // the sidebar already says "Dictado"
        window.toolbarStyle = .unified
        window.backgroundColor = Theme.canvasNSColor
        window.setContentSize(NSSize(width: 960, height: 740))
        window.contentMinSize = NSSize(width: 820, height: 560)
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("DictadoMainWindow2")
        return window
    }

    /// Switches section in an already open window (buttons inside the app).
    func select(_ section: MainSection) { model.section = section }

    func windowWillClose(_ notification: Notification) {
        // Back to a pure menu bar app: no Dock icon while the window is closed.
        NSApp.setActivationPolicy(.accessory)
    }
}

struct MainView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var model: MainWindowModel

    var body: some View {
        NavigationSplitView {
            Sidebar(controller: controller, selection: $model.section)
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
        } detail: {
            Group {
                switch model.section ?? .dictations {
                case .dictations:
                    HistoryView(controller: controller, search: model.search) {
                        VStack(alignment: .leading, spacing: 24) {
                            StatusHeader(controller: controller)
                            ShortcutStrip()
                        }
                    }
                case .howTo: HowToView()
                case .settings: SettingsView(controller: controller)
                case .about: AboutView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.canvas.ignoresSafeArea())
        }
        // Native search field, on the trailing side of the toolbar like Mail
        // or Notes. Typing from another section jumps to the history.
        .searchable(text: $model.search, placement: .toolbar, prompt: "Buscar dictados")
        .onChange(of: model.search) { _, text in
            if !text.isEmpty { model.section = .dictations }
        }
        .tint(Theme.accent)   // native toggles, pickers and buttons take the app colour
        .modifier(RenderingActiveState())
        .frame(minWidth: 820, minHeight: 560)
    }
}

/// Sidebar: app name, sections, and the app status at the bottom.
struct Sidebar: View {
    @ObservedObject var controller: AppController
    @Binding var selection: MainSection?

    var body: some View {
        List(selection: $selection) {
            ForEach(MainSection.allCases) { item($0) }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 9) {
                AppIconView(size: 30)
                    .padding(-3)
                Text("Dictado")
                    .font(Theme.display(24))
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 10)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SidebarStatus(controller: controller)
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
        }
    }

    private func item(_ section: MainSection) -> some View {
        Label {
            Text(section.title)
        } icon: {
            Image(systemName: section.symbol)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Theme.accent)
        }
        .tag(section)
    }
}

/// Small "is it working?" line at the bottom of the sidebar.
struct SidebarStatus: View {
    @ObservedObject var controller: AppController

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(Theme.text(11.5, .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .help("Whisper funciona en este Mac. El audio no sale de aquí.")
    }

    private var ready: Bool {
        controller.isReady && controller.accessibilityGranted && controller.microphoneGranted
    }

    private var color: Color {
        if case .failed = controller.modelStatus { return .red }
        return ready ? .green : .orange
    }

    private var text: String {
        if !controller.isReady { return "Preparando el modelo…" }
        if !ready { return "Faltan permisos" }
        return "Listo · todo en tu Mac"
    }
}

/// Page title and a one-line answer to "is it working?". It follows the
/// dictation live: coral while listening, grey while transcribing.
struct StatusHeader: View {
    @ObservedObject var controller: AppController

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Tus dictados")
                    .font(Theme.display(40))
                HStack(spacing: 8) {
                    StatusDot(color: status.color, pulsing: status.pulsing)
                    Text(status.title)
                        .font(Theme.text(13.5, .medium))
                        .foregroundStyle(status.calm ? .secondary : .primary)
                        .contentTransition(.opacity)
                }
                .animation(.easeOut(duration: 0.2), value: status.title)
            }

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 6) {
                if !controller.accessibilityGranted {
                    Button("Activar Accesibilidad…") { Permissions.openAccessibilitySettings() }
                        .accentButton()
                        .controlSize(.large)
                }
                if !controller.microphoneGranted {
                    Button("Activar el micrófono…") { Permissions.openMicrophoneSettings() }
                        .accentButton()
                }
            }
            .controlSize(.regular)
        }
    }

    private struct Status {
        var title: String
        var color: Color
        var pulsing = false
        var calm = true
    }

    private var status: Status {
        switch controller.phase {
        case .recording(.some): return Status(title: "Escuchando…", color: Theme.accent, pulsing: true, calm: false)
        case .transcribing: return Status(title: "Transcribiendo…", color: .secondary, pulsing: true, calm: false)
        case .idle, .recording(.none): break   // a tentative press may just be a shortcut
        }
        if let message = controller.statusMessage(for: controller.modelStatus) {
            if case .failed = controller.modelStatus { return Status(title: message, color: .red, calm: false) }
            return Status(title: message, color: .orange, pulsing: true, calm: false)
        }
        if !controller.accessibilityGranted {
            return Status(title: "Falta el permiso de Accesibilidad", color: .orange, pulsing: true, calm: false)
        }
        if !controller.microphoneGranted {
            return Status(title: "Falta el permiso de micrófono", color: .orange, pulsing: true, calm: false)
        }
        if let latency = controller.lastLatencyMs {
            return Status(title: "Listo para dictar · último dictado en \(Format.latency(latency))", color: .green)
        }
        return Status(title: "Listo para dictar", color: .green)
    }
}

/// Status dot with an optional "pulse" ring.
///
/// The pulse is computed from the clock on every frame (TimelineView) instead
/// of `withAnimation(.repeatForever)` in `onAppear`. That version leaked: the
/// dot appears during the window's first layout (the model is still loading,
/// so it pulses), and SwiftUI applied the never-ending animation to the other
/// layout changes of that pass too. The whole window kept moving by itself.
struct StatusDot: View {
    let color: Color
    var pulsing = false

    private static let period: Double = 1.4

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .background {
                if pulsing {
                    TimelineView(.animation) { context in
                        let t = context.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: Self.period) / Self.period
                        let eased = 1 - (1 - t) * (1 - t)   // ease-out
                        Circle()
                            .fill(color.opacity(0.35))
                            .scaleEffect(1 + 1.4 * eased)
                            .opacity(1 - eased)
                    }
                }
            }
    }
}

/// The three gestures, drawn as keyboard keys.
struct ShortcutStrip: View {
    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            shortcut(keys: ["⌥"], title: "Mantén y habla", detail: "Suelta para pegar")
            shortcut(keys: ["⌥", "espacio"], title: "Manos libres", detail: "⌥ para terminar")
            shortcut(keys: ["esc"], title: "Descartar", detail: "No se pega nada")
        }
    }

    private func shortcut(keys: [String], title: String, detail: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            HStack(spacing: 4) {
                ForEach(Array(keys.enumerated()), id: \.offset) { index, key in
                    if index > 0 {
                        Text("+").font(.system(size: 11, weight: .medium)).foregroundStyle(.tertiary)
                    }
                    Keycap(label: key)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Theme.text(12.5, .semibold))
                Text(detail).font(Theme.text(11.5)).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Keycap: View {
    let label: String

    var body: some View {
        Text(label)
            .font(.system(size: label.count > 1 ? 11 : 14, weight: .medium))
            .foregroundStyle(.primary.opacity(0.85))
            .padding(.horizontal, label.count > 1 ? 9 : 0)
            .frame(minWidth: 28, minHeight: 26)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Theme.card)
                    .shadow(color: .black.opacity(0.16), radius: 0, y: 1.5))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

/// Off-screen renders (portfolio images, demo film) are drawn in a window
/// that is never key, so switches would look switched off. There, controls
/// are drawn as in the active window.
enum RenderingMode {
    @MainActor static var drawAsActive = false
}

private struct RenderingActiveState: ViewModifier {
    func body(content: Content) -> some View {
        if RenderingMode.drawAsActive {
            content.environment(\.controlActiveState, .key)
        } else {
            content
        }
    }
}

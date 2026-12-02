import AppKit
import ServiceManagement
import SwiftUI

@main
struct DictadoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: delegate.controller)
        } label: {
            MenuBarIcon(controller: delegate.controller)
        }
        .menuBarExtraStyle(.menu)
        .commands {
            // The app menu while the window is open: About, Settings and Help
            // open the window on the matching section.
            CommandGroup(replacing: .appInfo) {
                Button("Acerca de Dictado") { delegate.show(.about) }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Ajustes…") { delegate.show(.settings) }
                    .keyboardShortcut(",")
            }
            CommandGroup(replacing: .help) {
                Button("Cómo funciona Dictado") { delegate.show(.howTo) }
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor lazy var controller = AppController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        Fonts.register()
        if SelfTest.runIfRequested() { return }
        if EditorEval.runIfRequested() { return }
        MainActor.assumeIsolated {
            AppearanceMode.current.apply()
            if AssetRenderer.runIfRequested() { return }
            if DemoFilm.runIfRequested() { return }
            controller.start()
            // Opened by the user: show the window. Opened at login: stay quietly
            // in the menu bar.
            if !Self.launchedAsLoginItem {
                MainWindowController.shared.show(controller: controller)
            }
        }
    }

    /// Opening the app again while it is already running (Finder, Spotlight,
    /// Launchpad) brings the window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated { MainWindowController.shared.show(controller: controller) }
        return false
    }

    @MainActor func show(_ section: MainSection) {
        MainWindowController.shared.show(controller: controller, section: section)
    }

    private static var launchedAsLoginItem: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == kAEOpenApplication
            && event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}

private struct MenuBarIcon: View {
    @ObservedObject var controller: AppController

    var body: some View {
        switch controller.phase {
        case .recording: Image(systemName: "mic.fill")
        case .transcribing: Image(systemName: "ellipsis.circle")
        case .idle: Image(systemName: controller.isReady ? "waveform" : "hourglass")
        }
    }
}

private struct MenuContent: View {
    @ObservedObject var controller: AppController
    @AppStorage(AppearanceMode.defaultsKey) private var appearance: AppearanceMode = .system
    @AppStorage(AppController.editingKey) private var aiEditing = true

    var body: some View {
        if let message = controller.statusMessage(for: controller.modelStatus) {
            Text(message)
        } else {
            Text("Listo · mantén ⌥ derecho para dictar")
        }
        if let latency = controller.lastLatencyMs {
            Text("Último dictado: \(latency) ms")
        }

        if !controller.accessibilityGranted {
            Divider()
            Button("⚠︎ Activar Accesibilidad (atajo y pegado)…") { Permissions.openAccessibilitySettings() }
        }
        if !controller.microphoneGranted {
            Button("⚠︎ Activar el micrófono…") { Permissions.openMicrophoneSettings() }
        }

        Divider()
        Button("Abrir Dictado…") { show(.dictations) }
            .keyboardShortcut("o")
        Button("Cómo funciona") { show(.howTo) }
        Button("Ajustes…") { show(.settings) }
            .keyboardShortcut(",")

        if controller.editorStatus != .notDownloaded {
            // Quick switch: free ~3.6 GB when another app needs the memory.
            Toggle("Limpieza con IA (≈3,6 GB al dictar)", isOn: $aiEditing)
                .onChange(of: aiEditing) { _, enabled in controller.setEditing(enabled) }
        }

        Picker("Apariencia", selection: $appearance) {
            ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
        }
        .onChange(of: appearance) { _, mode in mode.apply() }

        Divider()
        Button("Acerca de Dictado") { show(.about) }
        Button("Salir de Dictado") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func show(_ section: MainSection) {
        MainWindowController.shared.show(controller: controller, section: section)
    }
}

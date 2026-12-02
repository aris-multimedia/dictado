import AppKit
import DictadoCore
import SwiftUI

/// Renders the app's real SwiftUI views to PNG for the README and the
/// portfolio page, with fictitious demo data (never the user's history):
///
///     Dictado.app/Contents/MacOS/Dictado --render-assets docs/portfolio/img
///
/// Because these are the same views the app uses, the images stay in sync with
/// the design and no screen-recording permission is needed.
@MainActor
enum AssetRenderer {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--render-assets"), index + 1 < args.count else { return false }
        let dir = URL(fileURLWithPath: args[index + 1], isDirectory: true)
        // Let one run loop pass so TimelineViews and fonts are ready.
        DispatchQueue.main.async {
            do {
                try renderAll(to: dir)
                exit(0)
            } catch {
                FileHandle.standardError.write("render failed: \(error)\n".data(using: .utf8)!)
                exit(1)
            }
        }
        return true
    }

    static func renderAll(to dir: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)

        // Pill states on a transparent background.
        for (name, model) in pillStates {
            try save(PillView(model: model).padding(24), dir: dir, name: "pill-\(name)", scale: 3)
        }
        try save(PillStatesSheet(), dir: dir, name: "pill-states", scale: 2)
        try save(HeroMockup(), dir: dir, name: "hero", scale: 2)
        try save(MenuMockup().padding(30), dir: dir, name: "menu", scale: 2)
        try save(AppIconView(size: 1024), dir: dir, name: "app-icon", scale: 1)
        try renderMainWindow(to: dir)

        // macOS .iconset; scripts/make-icon.sh turns it into AppIcon.icns.
        let iconset = dir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
        try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            try save(AppIconView(size: CGFloat(points)), dir: iconset, name: "icon_\(points)x\(points)", scale: 1)
            try save(AppIconView(size: CGFloat(points)), dir: iconset, name: "icon_\(points)x\(points)@2x", scale: 2)
        }
        print("Rendered assets to \(dir.path)")
    }

    static var pillStates: [(String, PillModel)] {
        let speaking: [CGFloat] = [0.15, 0.35, 0.55, 0.4, 0.7, 0.9, 0.6, 0.8, 1.0]
        return [
            ("push-to-talk", PillModel(content: .recording(.pushToTalk), visible: true, levels: speaking)),
            ("hands-free", {
                let m = PillModel(content: .recording(.handsFree), visible: true, levels: speaking)
                m.elapsed = 14
                return m
            }()),
            ("transcribing", PillModel(content: .transcribing, visible: true)),
            ("done", PillModel(content: .done, visible: true)),
        ]
    }

    /// The real main window (AppKit + SwiftUI, including the List that
    /// ImageRenderer cannot draw), filled with demo data in an in-memory store.
    static func renderMainWindow(to dir: URL) throws {
        let light = try renderMainWindow(to: dir, appearance: .aqua, name: "main-window")
        let dark = try renderMainWindow(to: dir, appearance: .darkAqua, name: "main-window-dark")
        for section in [MainSection.howTo, .settings, .about] {
            try renderMainWindow(to: dir, appearance: .aqua, name: "section-\(section.rawValue)", section: section)
        }
        try renderMainWindow(to: dir, appearance: .darkAqua, name: "section-about-dark", section: .about)

        // The same screens inside a generic laptop, for the portfolio.
        try save(LaptopMockup { HeroMockup() }, dir: dir, name: "laptop-dictating", scale: 1.5)
        try save(LaptopMockup { DesktopScene(window: light, dark: false) }, dir: dir, name: "laptop-main-window", scale: 1.5)
        try save(LaptopMockup { DesktopScene(window: dark, dark: true) }, dir: dir, name: "laptop-main-window-dark", scale: 1.5)
    }

    @discardableResult
    private static func renderMainWindow(to dir: URL, appearance: NSAppearance.Name, name: String,
                                         section: MainSection = .dictations) throws -> NSImage {
        let rep = try captureWindow(appearance: appearance, section: section)
        guard let data = rep.representation(using: .png, properties: [:]),
              let cgImage = rep.cgImage else { throw RenderError.empty(name) }
        try data.write(to: dir.appendingPathComponent("\(name).png"))

        // Same window on the portfolio background, with rounded corners and shadow.
        let image = NSImage(cgImage: cgImage, size: rep.size)
        try save(WindowShot(image: image), dir: dir, name: "\(name)-mockup", scale: 2)
        return image
    }

    /// The real window (AppKit + SwiftUI) drawn off screen at 2x, with demo
    /// data in an in-memory history. `contentHeight` can be taller than a
    /// screen, to scroll through a long section in the demo film.
    static func captureWindow(appearance: NSAppearance.Name, section: MainSection,
                              dictations: [Dictation] = DemoData.dictations(),
                              contentHeight: CGFloat = 760) throws -> NSBitmapImageRep {
        RenderingMode.drawAsActive = true
        let controller = AppController(historyURL: nil)
        for dictation in dictations.reversed() {
            _ = try controller.history?.insert(dictation)
        }
        controller.simulateReadyForRendering()

        let model = MainWindowModel()
        model.section = section
        let window = MainWindowController.makeWindow(controller: controller, model: model)
        window.setFrameAutosaveName("")
        window.appearance = NSAppearance(named: appearance)
        window.setContentSize(NSSize(width: 960, height: contentHeight))
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()
        window.makeKey()                                           // controls drawn active, not greyed
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))   // let SwiftUI lay out and load
        window.makeFirstResponder(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        let scale: CGFloat = 2
        guard let frameView = window.contentView?.superview,
              let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(frameView.bounds.width * scale), pixelsHigh: Int(frameView.bounds.height * scale),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
            throw RenderError.empty("window")
        }
        rep.size = frameView.bounds.size
        frameView.cacheDisplay(in: frameView.bounds, to: rep)
        window.orderOut(nil)
        return rep
    }

    private static func save<V: View>(_ view: V, dir: URL, name: String, scale: CGFloat) throws {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light))
        renderer.scale = scale
        guard let cg = renderer.cgImage else { throw RenderError.empty(name) }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let data = rep.representation(using: .png, properties: [:]) else { throw RenderError.empty(name) }
        try data.write(to: dir.appendingPathComponent("\(name).png"))
    }

    enum RenderError: Error { case empty(String) }
}

// MARK: - Demo data (fictitious)

enum DemoData {
    static func dictations(now: Date = Date()) -> [Dictation] {
        func ago(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }
        return [
            Dictation(id: 1, createdAt: ago(3),
                      text: "Refactoriza el servicio de pagos para que los reintentos usen backoff exponencial y añade un test para el caso de timeout.",
                      audioSeconds: 9, latencyMs: 640, appName: "Code", appBundleID: "com.microsoft.VSCode", language: "es"),
            Dictation(id: 2, createdAt: ago(26),
                      text: "Bon dia! Us passo l'enllaç a la presentació de dijous. Si podeu, reviseu la part de costos abans de la reunió.",
                      audioSeconds: 8, latencyMs: 610, appName: "Mail", appBundleID: "com.apple.mail", language: "ca"),
            Dictation(id: 3, createdAt: ago(71),
                      text: "Can you check why the CI pipeline only fails on macOS? It looks like a signing issue with the test bundle.",
                      audioSeconds: 7, latencyMs: 590, appName: "Safari", appBundleID: "com.apple.Safari", language: "en"),
            Dictation(id: 4, createdAt: ago(118),
                      text: "Apunta: llamar al taller a las cinco, revisar el presupuesto del viaje y mandar las fotos a Laura.",
                      audioSeconds: 6, latencyMs: 570, appName: "Notas", appBundleID: "com.apple.Notes", language: "es"),
            Dictation(id: 5, createdAt: ago(60 * 24 + 40),
                      text: "Documenta en un ADR por qué elegimos WhisperKit frente a whisper.cpp, con la tabla del benchmark y lo que descartamos.",
                      audioSeconds: 10, latencyMs: 700, appName: "Code", appBundleID: "com.microsoft.VSCode", language: "es"),
            Dictation(id: 6, createdAt: ago(60 * 24 + 95),
                      text: "Vale, lo hablamos mañana después del daily y cerramos el alcance del sprint.",
                      audioSeconds: 5, latencyMs: 560, appName: "Mail", appBundleID: "com.apple.mail", language: "es"),
        ]
    }
}

// MARK: - Palette for the mockups

private enum Mock {
    static let paper = Color(hex: 0xEFEBE4)                               // warm paper
    static let sand = Color(hex: 0xDDD5C6)
    static let ink = Color(hex: 0x1C1A18)
    static let coral = Theme.accent                                         // brand accent #E8553D
}

// MARK: - App icon

/// Graphite squircle with a waveform; the centre bar carries the accent colour.
struct AppIconView: View {
    let size: CGFloat

    var body: some View {
        let body = size * 824 / 1024            // Apple's icon grid: 824 pt body in a 1024 canvas
        let heights: [CGFloat] = [0.22, 0.42, 0.66, 0.92, 0.66, 0.42, 0.22]
        ZStack {
            RoundedRectangle(cornerRadius: body * 0.225, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.20), Color(white: 0.07)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(
                    RoundedRectangle(cornerRadius: body * 0.225, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: max(0.5, body * 0.004)))
                .frame(width: body, height: body)
                .shadow(color: .black.opacity(0.30), radius: size * 0.02, y: size * 0.012)

            HStack(spacing: body * 0.045) {
                ForEach(heights.indices, id: \.self) { i in
                    Capsule()
                        .fill(i == 3 ? Mock.coral : Color.white)
                        .frame(width: body * 0.065, height: body * 0.5 * heights[i])
                }
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Mockups

/// The four pill states side by side, with captions.
struct PillStatesSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            Text("Una sola píldora, cuatro estados")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Mock.ink)
            HStack(alignment: .top, spacing: 48) {
                ForEach(Array(AssetRenderer.pillStates.enumerated()), id: \.offset) { index, state in
                    VStack(spacing: 16) {
                        PillView(model: state.1)
                            .frame(height: 60)
                        Text(captions[index].0)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Mock.ink)
                        Text(captions[index].1)
                            .font(.system(size: 13))
                            .foregroundStyle(Mock.ink.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .frame(width: 170)
                    }
                }
            }
        }
        .padding(56)
        .background(Mock.paper)
    }

    private let captions = [
        ("Mantener ⌥ derecho", "Graba mientras mantienes la tecla. Solo la onda: nada que distraiga."),
        ("Manos libres", "⌥ + Espacio. Descartar a la izquierda, confirmar a la derecha."),
        ("Transcribiendo", "El modelo trabaja en el Mac. Unos 0,6 s en una frase corta."),
        ("Pegado", "El texto ya está en la app y en el portapapeles."),
    ]
}

/// A desktop scene: an editor receiving dictated text and the pill recording.
struct HeroMockup: View {
    private let width: CGFloat = 1440
    private let height: CGFloat = 900

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Mock.paper, Mock.sand], startPoint: .top, endPoint: .bottom)

            menuBar

            editorWindow
                .padding(.top, 230)

            PillView(model: AssetRenderer.pillStates[1].1)
                .scaleEffect(1.5)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 64)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    private var menuBar: some View {
        HStack(spacing: 22) {
            Spacer()
            Image(systemName: "waveform")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Mock.coral)
            Image(systemName: "wifi").font(.system(size: 14, weight: .medium))
            Image(systemName: "battery.75percent").font(.system(size: 16))
            Text("lun 30 nov  18:12").font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(Mock.ink.opacity(0.85))
        .padding(.horizontal, 22)
        .frame(height: 30)
        .background(Color.white.opacity(0.45))
    }

    private var editorWindow: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ForEach([Color(red: 1, green: 0.37, blue: 0.34),
                         Color(red: 1, green: 0.74, blue: 0.18),
                         Color(red: 0.16, green: 0.79, blue: 0.25)], id: \.self) { color in
                    Circle().fill(color).frame(width: 12, height: 12)
                }
                Spacer()
                Text("Chat con el agente").font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.45))
                Spacer()
                Color.clear.frame(width: 52, height: 1)
            }
            .padding(.horizontal, 16)
            .frame(height: 40)

            Divider().overlay(Color.white.opacity(0.08))

            VStack(alignment: .leading, spacing: 22) {
                bubble("Ya está el endpoint de facturas. ¿Algo más?", fromAgent: true)
                VStack(alignment: .leading, spacing: 10) {
                    (Text("Sí: refactoriza el servicio de pagos para que los reintentos usen backoff exponencial y añade un test para el caso de timeout")
                        + Text("▍").foregroundColor(Mock.coral))
                        .font(.system(size: 19))
                        .lineSpacing(5)
                        .foregroundStyle(.white.opacity(0.95))
                    Text("dictado · castellano · 0,64 s")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.35))
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.06)))
            }
            .padding(28)
        }
        .frame(width: 860)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(white: 0.11))
            .shadow(color: .black.opacity(0.22), radius: 40, y: 20))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
    }

    private func bubble(_ text: String, fromAgent: Bool) -> some View {
        Text(text)
            .font(.system(size: 16))
            .foregroundStyle(.white.opacity(0.6))
    }
}

/// A captured window placed on the warm background with a macOS-like shadow.
struct WindowShot: View {
    let image: NSImage

    var body: some View {
        Image(nsImage: image)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.22), radius: 34, y: 18))
            .padding(64)
            .background(Mock.paper)
    }
}

/// The menu bar menu.
struct MenuMockup: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            item("Listo · mantén ⌥ derecho para dictar", dim: true)
            item("Último dictado: 640 ms", dim: true)
            separator
            item("Historial…", shortcut: "⌘H")
            item("Cómo se usa", chevron: true)
            item("Abrir al iniciar sesión", check: true)
            separator
            item("Salir de Dictado", shortcut: "⌘Q")
        }
        .padding(5)
        .frame(width: 300)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(white: 0.97))
            .shadow(color: .black.opacity(0.2), radius: 18, y: 8))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.black.opacity(0.12)))
    }

    private var separator: some View {
        Divider().padding(.horizontal, 10).padding(.vertical, 5)
    }

    private func item(_ title: String, shortcut: String? = nil, dim: Bool = false,
                      chevron: Bool = false, check: Bool = false) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .semibold))
                .opacity(check ? 1 : 0)
                .frame(width: 14)
            Text(title)
                .foregroundStyle(dim ? Color.secondary : Color.primary)
            Spacer()
            if let shortcut { Text(shortcut).foregroundStyle(.secondary) }
            if chevron { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 8)
        .frame(height: 24)
    }
}

// MARK: - Laptop

/// A generic laptop seen from the front (no brand, no notch) with a
/// 1440×900 screen. The screen shows whatever view it is given.
struct LaptopMockup<Screen: View>: View {
    @ViewBuilder var screen: Screen

    private let screenSize = CGSize(width: 1440, height: 900)
    private let bezel: CGFloat = 26

    var body: some View {
        let lidWidth = screenSize.width + bezel * 2
        VStack(spacing: 0) {
            // Lid
            screen
                .frame(width: screenSize.width, height: screenSize.height)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .padding(.horizontal, bezel)
                .padding(.top, bezel + 4)
                .padding(.bottom, bezel)
                .background(
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(LinearGradient(colors: [Color(white: 0.13), Color(white: 0.06)],
                                             startPoint: .top, endPoint: .bottom)))
                .overlay(
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .strokeBorder(Color(white: 0.42), lineWidth: 2))

            // Base: a thin aluminium slab, slightly wider than the lid,
            // with the recess for opening it.
            ZStack(alignment: .top) {
                UnevenRoundedRectangle(bottomLeadingRadius: 26, bottomTrailingRadius: 26, style: .continuous)
                    .fill(LinearGradient(colors: [Color(white: 0.90), Color(white: 0.74), Color(white: 0.58)],
                                         startPoint: .top, endPoint: .bottom))
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: [Color(white: 0.62), Color(white: 0.80)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 230, height: 9)
            }
            .frame(width: lidWidth * 1.14, height: 24)
            .background(
                Ellipse()
                    .fill(Color.black.opacity(0.28))
                    .frame(width: lidWidth * 1.10, height: 26)
                    .blur(radius: 18)
                    .offset(y: 22))
        }
        .padding(.horizontal, 90)
        .padding(.top, 90)
        .padding(.bottom, 110)
        .background(Mock.paper)
    }
}

/// A plain desktop (warm in light mode, graphite in dark) with the menu bar
/// and a captured window in the middle.
struct DesktopScene: View {
    let window: NSImage
    let dark: Bool

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: dark ? [Color(white: 0.22), Color(white: 0.10)] : [Mock.paper, Mock.sand],
                           startPoint: .top, endPoint: .bottom)

            HStack(spacing: 22) {
                Spacer()
                Image(systemName: "waveform")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Mock.coral)
                Image(systemName: "wifi").font(.system(size: 14, weight: .medium))
                Image(systemName: "battery.75percent").font(.system(size: 16))
                Text("lun 30 nov  21:15").font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(dark ? Color.white.opacity(0.85) : Mock.ink.opacity(0.85))
            .padding(.horizontal, 22)
            .frame(height: 30)
            .background(dark ? Color.black.opacity(0.25) : Color.white.opacity(0.45))

            Image(nsImage: window)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(dark ? Color.white.opacity(0.14) : Color.black.opacity(0.12), lineWidth: 0.5))
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black)
                    .shadow(color: .black.opacity(dark ? 0.5 : 0.25), radius: 40, y: 20))
                .frame(maxHeight: .infinity)
                .padding(.top, 30)
        }
        .frame(width: 1440, height: 900)
        .clipped()
    }
}

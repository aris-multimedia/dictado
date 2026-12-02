import AppKit
import DictadoCore
import SwiftUI

/// Renders the demo video of the website frame by frame, from the app's real
/// views (pill, main window, settings) with fictitious data. No screen
/// recording, no microphone: the film is reproducible with one command.
///
///     Dictado --render-film <dir>      # JPEG frames in <dir>; scripts/render-film.sh encodes them
///
/// Timeline (30 fps, dark mode):
///   0–15 s   two dictations into a chat window: push-to-talk with a list, then hands-free
///   15–21 s  the main window, history
///   21–28 s  settings, scrolling down to the AI clean-up
///   28–32 s  about, fade out
@MainActor
enum DemoFilm {
    static let fps = 30.0
    static let duration = 32.0
    static let size = CGSize(width: 1440, height: 900)
    static let scale: CGFloat = 4.0 / 3.0                 // 1920 × 1200

    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        if let index = args.firstIndex(of: "--render-shots"), index + 1 < args.count {
            let dir = URL(fileURLWithPath: args[index + 1], isDirectory: true)
            DispatchQueue.main.async {
                do {
                    try renderShots(to: dir)
                    exit(0)
                } catch {
                    FileHandle.standardError.write("shots failed: \(error)\n".data(using: .utf8)!)
                    exit(1)
                }
            }
            return true
        }
        guard let index = args.firstIndex(of: "--render-film"), index + 1 < args.count else { return false }
        let dir = URL(fileURLWithPath: args[index + 1], isDirectory: true)
        DispatchQueue.main.async {
            do {
                try render(to: dir)
                exit(0)
            } catch {
                FileHandle.standardError.write("film failed: \(error)\n".data(using: .utf8)!)
                exit(1)
            }
        }
        return true
    }

    // MARK: - Script

    static let firstDictation = """
    Revisa el componente del historial y añade un test para comprobar que las fechas se guardan bien. Después prepara la release con:
    - el changelog
    - la versión 0.2.0
    - las capturas nuevas
    """
    static let secondDictation = "Bon dia! Us passo l'enllaç a la presentació de dijous. Si podeu, reviseu la part de costos abans de la reunió."

    /// The history shown after the dictations: the two new ones on top.
    static var history: [Dictation] {
        let now = Date()
        // The demo history without its own Catalan line (the film adds one).
        var items = DemoData.dictations(now: now.addingTimeInterval(-600)).filter { $0.language != "ca" }
        items.insert(Dictation(id: 101, createdAt: now.addingTimeInterval(-40), text: secondDictation,
                               audioSeconds: 6, latencyMs: 540, appName: "Mail", appBundleID: "com.apple.mail",
                               language: "ca"), at: 0)
        items.insert(Dictation(id: 100, createdAt: now.addingTimeInterval(-70), text: firstDictation,
                               audioSeconds: 12, latencyMs: 1_840, appName: "Code", appBundleID: "com.microsoft.VSCode",
                               language: "es",
                               originalText: "Vale, pues revisa el componente del historial, ¿vale? Y añade un test para comprobar que las fechas se guardan bien. Y después, eh, prepara la release con el changelog, la versión 0.2.0 y las capturas nuevas."),
                     at: 0)
        return items
    }

    // MARK: - Rendering

    static func render(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        NSApp.activate(ignoringOtherApps: true)

        let main = try image(AssetRenderer.captureWindow(appearance: .darkAqua, section: .dictations, dictations: history))
        // A window cannot be taller than the screen: as tall as it gets.
        let settings = try image(AssetRenderer.captureWindow(appearance: .darkAqua, section: .settings,
                                                            dictations: history, contentHeight: 1_640))
        let settingsScroll = max(0, settings.size.height - 760 - 30)
        let about = try image(AssetRenderer.captureWindow(appearance: .darkAqua, section: .about, dictations: history))

        let frames = Int(duration * fps)
        for frame in 0..<frames {
            let t = Double(frame) / fps
            let scrolled = scrolledWindow(settings, scroll: ramp(t, 23, 27.2) * settingsScroll)
            let view = FilmFrame(t: t, main: main, settings: scrolled, about: about)
                .environment(\.colorScheme, .dark)
            let renderer = ImageRenderer(content: view)
            renderer.scale = scale
            guard let cg = renderer.cgImage else { throw AssetRenderer.RenderError.empty("frame \(frame)") }
            let rep = NSBitmapImageRep(cgImage: cg)
            guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.92]) else {
                throw AssetRenderer.RenderError.empty("frame \(frame)")
            }
            try data.write(to: dir.appendingPathComponent(String(format: "f%04d.jpg", frame)))
        }
        print("Rendered \(frames) frames to \(dir.path)")
    }

    /// Screenshots of the real window for the website (v0.2), dark first.
    ///
    ///     Dictado --render-shots <dir>
    static func renderShots(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSApp.activate(ignoringOtherApps: true)
        let shots: [(String, NSAppearance.Name, MainSection, CGFloat)] = [
            ("app-dictados-oscuro", .darkAqua, .dictations, 760),
            ("app-ajustes-oscuro", .darkAqua, .settings, 1_640),
            ("app-como-funciona-oscuro", .darkAqua, .howTo, 760),
            ("app-acerca-oscuro", .darkAqua, .about, 760),
            ("app-dictados-claro", .aqua, .dictations, 760),
            ("app-ajustes-claro", .aqua, .settings, 1_640),
        ]
        for (name, appearance, section, height) in shots {
            NSApp.appearance = NSAppearance(named: appearance)
            let rep = try AssetRenderer.captureWindow(appearance: appearance, section: section,
                                                      dictations: history, contentHeight: height)
            guard let data = rep.representation(using: .png, properties: [:]) else {
                throw AssetRenderer.RenderError.empty(name)
            }
            try data.write(to: dir.appendingPathComponent("\(name).png"))
        }
        print("Rendered \(shots.count) shots to \(dir.path)")
    }

    /// The settings window "scrolled": title bar and sidebar stay, the page
    /// on the right moves up by `scroll` points.
    static func scrolledWindow(_ full: NSImage, scroll: Double, visibleHeight: CGFloat = 760,
                               sidebarWidth: CGFloat = 221, toolbarHeight: CGFloat = 52) -> NSImage {
        let width = full.size.width
        let size = NSSize(width: width, height: visibleHeight)
        return NSImage(size: size, flipped: true) { _ in
            let fullHeight = full.size.height
            // NSImage source rects are bottom-up: convert from top-down.
            func draw(_ dest: NSRect, fromTop y: CGFloat) {
                let source = NSRect(x: dest.minX, y: fullHeight - y - dest.height, width: dest.width, height: dest.height)
                full.draw(in: dest, from: source, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
            }
            draw(NSRect(x: 0, y: 0, width: sidebarWidth, height: visibleHeight), fromTop: 0)
            draw(NSRect(x: sidebarWidth, y: toolbarHeight, width: width - sidebarWidth, height: visibleHeight - toolbarHeight),
                 fromTop: toolbarHeight + CGFloat(scroll))
            draw(NSRect(x: sidebarWidth, y: 0, width: width - sidebarWidth, height: toolbarHeight), fromTop: 0)
            return true
        }
    }

    private static func image(_ rep: NSBitmapImageRep) throws -> NSImage {
        guard let cg = rep.cgImage else { throw AssetRenderer.RenderError.empty("window") }
        return NSImage(cgImage: cg, size: rep.size)
    }

    /// 0 before `a`, 1 after `b`, eased in between.
    static func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double {
        guard t > a else { return 0 }
        guard t < b else { return 1 }
        let x = (t - a) / (b - a)
        return x * x * (3 - 2 * x)
    }
}

// MARK: - One frame

@MainActor
private struct FilmFrame: View {
    let t: Double
    let main: NSImage
    let settings: NSImage
    let about: NSImage

    var body: some View {
        ZStack {
            Desktop()
            ChatScene(t: t)
                .opacity(1 - DemoFilm.ramp(t, 15, 16))
            WindowScene(image: main, zoom: 1 + 0.05 * DemoFilm.ramp(t, 15.5, 21), scroll: 0, visibleHeight: 760)
                .opacity(DemoFilm.ramp(t, 15, 16) * (1 - DemoFilm.ramp(t, 21, 22)))
            WindowScene(image: settings, zoom: 1, scroll: 0, visibleHeight: 760)
                .opacity(DemoFilm.ramp(t, 21, 22) * (1 - DemoFilm.ramp(t, 28, 29)))
            WindowScene(image: about, zoom: 1 + 0.03 * DemoFilm.ramp(t, 28.5, 32), scroll: 0, visibleHeight: 760)
                .opacity(DemoFilm.ramp(t, 28, 29))
            Color.black.opacity(DemoFilm.ramp(t, 31.2, 32))
        }
        .frame(width: DemoFilm.size.width, height: DemoFilm.size.height)
        .clipped()
    }
}

/// Graphite desktop with the menu bar and Dictado's icon.
@MainActor
private struct Desktop: View {
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(white: 0.20), Color(white: 0.09)], startPoint: .top, endPoint: .bottom)
            HStack(spacing: 22) {
                Spacer()
                Image(systemName: "waveform")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Image(systemName: "wifi").font(.system(size: 14, weight: .medium))
                Image(systemName: "battery.75percent").font(.system(size: 16))
                Text("mié 2 dic  18:40").font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(Color.white.opacity(0.85))
            .padding(.horizontal, 22)
            .frame(height: 30)
            .background(Color.black.opacity(0.25))
        }
    }
}

/// The real window, with rounded corners and shadow. `scroll` moves the
/// content under a fixed title bar, as if the user scrolled the page.
@MainActor
private struct WindowScene: View {
    let image: NSImage
    let zoom: Double
    let scroll: Double
    let visibleHeight: CGFloat

    private let titleBar: CGFloat = 52

    var body: some View {
        let width = image.size.width
        let fullHeight = image.size.height
        ZStack(alignment: .top) {
            Image(nsImage: image)
                .offset(y: -scroll)
                .frame(width: width, height: visibleHeight, alignment: .top)
                .clipped()
            Image(nsImage: image)
                .frame(width: width, height: fullHeight, alignment: .top)
                .frame(width: width, height: titleBar, alignment: .top)
                .clipped()
        }
        .frame(width: width, height: visibleHeight)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.black).shadow(color: .black.opacity(0.5), radius: 40, y: 20))
        .scaleEffect(zoom)
        .padding(.top, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Dictation into a chat

@MainActor
private struct ChatScene: View {
    let t: Double

    // Beats (seconds).
    private let rec1 = (start: 1.0, end: 5.2)
    private let paste1 = 6.0
    private let send1 = 8.0
    private let rec2 = (start: 9.0, end: 12.6)
    private let paste2 = 13.4

    var body: some View {
        ZStack {
            chatWindow
                .padding(.top, 120)
                .frame(maxHeight: .infinity, alignment: .top)
            if let pill {
                PillView(model: pill)
                    .scaleEffect(1.5)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 64)
            }
        }
    }

    // MARK: Pill

    private var pill: PillModel? {
        if t >= rec1.start, t < rec1.end {
            return PillModel(content: .recording(.pushToTalk), visible: true, levels: levels)
        }
        if t >= rec1.end, t < paste1 { return PillModel(content: .transcribing, visible: true) }
        if t >= paste1, t < paste1 + 1 { return PillModel(content: .done, visible: true) }
        if t >= rec2.start, t < rec2.end {
            let model = PillModel(content: .recording(.handsFree), visible: true, levels: levels)
            model.elapsed = t - rec2.start
            return model
        }
        if t >= rec2.end, t < paste2 { return PillModel(content: .transcribing, visible: true) }
        if t >= paste2, t < paste2 + 1 { return PillModel(content: .done, visible: true) }
        return nil
    }

    /// Voice-like levels: syllables (fast) under phrases (slow), the newest last.
    private var levels: [CGFloat] {
        (0..<PillModel.historyLength).map { i in
            let time = t - Double(PillModel.historyLength - 1 - i) * 0.045
            let syllable = abs(sin(time * 9.0 + 1.3 * sin(time * 2.1)))
            let phrase = 0.55 + 0.45 * sin(time * 1.7)
            return CGFloat(max(0.12, min(1, 0.25 + 0.75 * syllable * phrase)))
        }
    }

    // MARK: Window

    private var inputText: String {
        if t >= paste2 { return DemoFilm.secondDictation }
        if t >= paste1, t < send1 { return DemoFilm.firstDictation }
        return ""
    }

    private var sent: Bool { t >= send1 }

    private var chatWindow: some View {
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

            VStack(alignment: .leading, spacing: 20) {
                Text("Ya está el endpoint de facturas. ¿Algo más?")
                    .font(.system(size: 16))
                    .foregroundStyle(.white.opacity(0.6))
                if sent {
                    message(DemoFilm.firstDictation, caret: false)
                        .opacity(DemoFilm.ramp(t, send1, send1 + 0.3))
                    Text("Hecho. Preparo la release con esos tres puntos.")
                        .font(.system(size: 16))
                        .foregroundStyle(.white.opacity(0.6))
                        .opacity(DemoFilm.ramp(t, send1 + 0.6, send1 + 1.0))
                }
                Spacer(minLength: 0)
                input
            }
            .padding(28)
            .frame(height: 560)
        }
        .frame(width: 900)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(white: 0.11))
            .shadow(color: .black.opacity(0.35), radius: 40, y: 20))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
    }

    private func message(_ text: String, caret: Bool) -> some View {
        (Text(text) + Text(caret ? "▍" : "").foregroundColor(Theme.accent))
            .font(.system(size: 17))
            .lineSpacing(5)
            .foregroundStyle(.white.opacity(0.95))
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.06)))
    }

    private var input: some View {
        let blink = Int(t * 2) % 2 == 0
        return HStack(alignment: .top, spacing: 0) {
            if inputText.isEmpty {
                (Text(blink ? "▍" : " ").foregroundColor(Theme.accent) + Text("Escribe un mensaje").foregroundColor(.white.opacity(0.3)))
                    .font(.system(size: 17))
            } else {
                (Text(inputText) + Text(blink ? "▍" : " ").foregroundColor(Theme.accent))
                    .font(.system(size: 17))
                    .lineSpacing(5)
                    .foregroundStyle(.white.opacity(0.95))
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.white.opacity(0.12)))
    }
}

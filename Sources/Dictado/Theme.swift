import AppKit
import CoreText
import SwiftUI

/// Dictado's own look: warm paper, one coral accent (the centre bar of the
/// icon) and a serif with character for page titles. Everything else uses
/// the system font and native controls, so it still feels like a Mac app.
/// Every colour has a light and a dark variant.
enum Theme {
    // MARK: Colours

    /// Window background: warm paper / warm graphite.
    static let canvas = dynamic(light: 0xF6F3EE, dark: 0x1C1A18)
    /// Cards that hold content.
    static let card = dynamic(light: 0xFFFFFF, dark: 0x272522)
    /// Secondary surface (notes, hints).
    static let surface = dynamic(light: 0xEFEBE4, dark: 0x23211E)
    /// The app accent, the coral of the icon. Also the tint of native controls.
    static let accent = Color(hex: 0xEE5A3B)
    /// Hairline around cards and between rows.
    static let hairline = dynamicGray(light: (0x1C1A18, 0.10), dark: (0xF6F3EE, 0.10))
    /// Row under the pointer.
    static let hover = dynamicGray(light: (0x1C1A18, 0.04), dark: (0xF6F3EE, 0.05))

    static var canvasNSColor: NSColor { nsDynamic(light: 0xF6F3EE, dark: 0x1C1A18) }

    // MARK: Type

    /// Instrument Serif for page titles and the app name. Falls back to the
    /// system serif (New York) if the bundled font is missing.
    static func display(_ size: CGFloat) -> Font {
        Fonts.available ? .custom("Instrument Serif", size: size) : .system(size: size, weight: .regular, design: .serif)
    }

    /// Body text: the system font (SF Pro), like any Mac app.
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    // MARK: Helpers

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: nsDynamic(light: light, dark: dark))
    }

    private static func nsDynamic(light: UInt32, dark: UInt32) -> NSColor {
        NSColor(name: nil) { $0.isDark ? NSColor(hex: dark) : NSColor(hex: light) }
    }

    private static func dynamicGray(light: (UInt32, CGFloat), dark: (UInt32, CGFloat)) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let c = appearance.isDark ? dark : light
            return NSColor(hex: c.0).withAlphaComponent(c.1)
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }
}

extension NSAppearance {
    var isDark: Bool { bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }
}

// MARK: - Fonts

/// Registers the bundled display font (Contents/Resources/Fonts) for this
/// process. Without it (e.g. `swift run`) the system serif is used.
enum Fonts {
    nonisolated(unsafe) private(set) static var available = false

    static func register() {
        guard !available,
              let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts"),
              !urls.isEmpty else { return }
        CTFontManagerRegisterFontURLs(urls as CFArray, .process, true, nil)
        available = true
    }
}

// MARK: - Appearance

/// Light, dark or follow the system. Stored in UserDefaults.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    static let defaultsKey = "appearance"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Sistema"
        case .light: return "Claro"
        case .dark: return "Oscuro"
        }
    }

    static var current: AppearanceMode {
        AppearanceMode(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .system
    }

    @MainActor func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

// MARK: - Surfaces

/// White (or dark) rounded card with a hairline border, for content.
struct CardBackground: ViewModifier {
    var radius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

extension View {
    func card(radius: CGFloat = 16) -> some View { modifier(CardBackground(radius: radius)) }

    /// Liquid Glass (macOS 26) for controls that float over content, such as
    /// the search field. Falls back to a card on older systems or SDKs.
    @ViewBuilder func glassCapsule() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: .capsule)
        } else {
            self.card(radius: 99)
        }
        #else
        self.card(radius: 99)
        #endif
    }

    /// Prominent Liquid Glass button tinted with the brand accent, or the
    /// classic prominent button before macOS 26.
    @ViewBuilder func accentButton() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glassProminent).tint(Theme.accent)
        } else {
            self.buttonStyle(.borderedProminent).tint(Theme.accent)
        }
        #else
        self.buttonStyle(.borderedProminent).tint(Theme.accent)
        #endif
    }

    /// Secondary Liquid Glass button.
    @ViewBuilder func glassButton() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
        #else
        self.buttonStyle(.bordered)
        #endif
    }
}

// MARK: - App icons in the history

/// The icon of the app a dictation went to, looked up once per bundle id.
enum AppIcons {
    @MainActor private static var cache: [String: NSImage] = [:]

    @MainActor static func icon(bundleID: String?) -> NSImage? {
        guard let bundleID else { return nil }
        if let cached = cache[bundleID] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        cache[bundleID] = image
        return image
    }
}

/// The author, credited discreetly at the bottom of About.
enum Author {
    static let name = "Adrià León Aris"
    static let url = URL(string: "https://arismultimedia.com")!

    /// Aris Multimedia logo mark (bundled SVG), drawn as a template so it
    /// takes the surrounding text colour.
    static let logo: NSImage? = {
        guard let url = Bundle.main.url(forResource: "ArisLogo", withExtension: "svg"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.isTemplate = true
        return image
    }()
}

// MARK: - Switch

/// The native macOS switch. Off screen (portfolio images, demo film) the
/// window is never active and the native switch is drawn greyed out as if
/// it were off, so there it is drawn by hand with the same shape and colour.
struct AppSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        if RenderingMode.drawAsActive {
            Capsule()
                .fill(configuration.isOn ? Theme.accent : Color.gray.opacity(0.35))
                .frame(width: 38, height: 22)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                        .padding(2)
                }
        } else {
            Toggle(configuration).toggleStyle(.switch)
        }
    }
}

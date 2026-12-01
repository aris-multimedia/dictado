import AppKit
import CoreGraphics

/// Puts the text on the clipboard and simulates Cmd+V in the frontmost app.
///
/// The text deliberately stays on the clipboard afterwards (same as Wispr Flow),
/// so it can be pasted again if it landed in the wrong place.
enum Paster {
    private static let vKeyCode: CGKeyCode = 9  // kVK_ANSI_V (same position on Spanish layout)

    static func paste(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        let source = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        // Set flags explicitly so a physically held Option key does not turn this into Cmd+Option+V.
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cgAnnotatedSessionEventTap)
        up?.post(tap: .cgAnnotatedSessionEventTap)
    }
}

// Logs every change of Dictado's floating pill window, as the window server
// sees it: whether it is on screen, its position, and the screen the mouse is
// on. Used to diagnose the invisible pill (docs/incidencias/0001).
//
//   swiftc -O scripts/diagnostics/pill-window-log.swift -o /tmp/pill-window-log
//   /tmp/pill-window-log [seconds]     # default 600, then dictate as usual
//
// Needs no permission: it only reads window metadata, never pixels.
import AppKit
import CoreGraphics

let seconds = CommandLine.arguments.dropFirst().first.flatMap(Double.init) ?? 600
let end = Date().addingTimeInterval(seconds)
let clock = DateFormatter()
clock.dateFormat = "HH:mm:ss.SSS"
let pillLayer = Int(CGWindowLevelForKey(.statusWindow))  // the panel uses .statusBar
var last: String? = nil

while Date() < end {
    let windows = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    let pill = windows.filter {
        $0[kCGWindowOwnerName as String] as? String == "Dictado"
            && $0[kCGWindowLayer as String] as? Int == pillLayer
    }.map { w -> String in
        let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
        let onscreen = w[kCGWindowIsOnscreen as String] as? Bool ?? false
        return "window \(w[kCGWindowNumber as String] ?? "?") onscreen=\(onscreen) x=\(b["X"] ?? "?") y=\(b["Y"] ?? "?")"
    }.joined(separator: " | ")

    if pill != last {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) }?.localizedName ?? "none"
        print(clock.string(from: Date()), pill.isEmpty ? "no pill window" : pill, "| mouse on", screen)
        fflush(stdout)
        last = pill
    }
    usleep(80_000)
}

// Prints the Spaces (desktops) a window belongs to and the Space each display
// is showing. If Dictado's pill belongs to none of the current Spaces, it is
// "shown" but invisible (docs/incidencias/0001).
//
//   swiftc -O scripts/diagnostics/pill-spaces.swift -o /tmp/pill-spaces
//   /tmp/pill-spaces <window number>...   # numbers from pill-window-log
//
// Uses private CoreGraphics (SkyLight) calls, loaded at run time. Fine for a
// diagnostic on your own Mac; never ship this in the app.
import CoreGraphics
import Foundation

typealias MainConnection = @convention(c) () -> Int32
typealias CopySpacesForWindows = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?
typealias CopyManagedDisplaySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?

guard let cg = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_NOW),
      let mainSym = dlsym(cg, "CGSMainConnectionID"),
      let spacesSym = dlsym(cg, "CGSCopySpacesForWindows"),
      let displaysSym = dlsym(cg, "CGSCopyManagedDisplaySpaces") else {
    print("These private calls are not available on this macOS version.")
    exit(1)
}
let connection = unsafeBitCast(mainSym, to: MainConnection.self)()
let spacesFor = unsafeBitCast(spacesSym, to: CopySpacesForWindows.self)
let displaySpaces = unsafeBitCast(displaysSym, to: CopyManagedDisplaySpaces.self)

for window in CommandLine.arguments.dropFirst().compactMap({ Int($0) }) {
    let spaces = spacesFor(connection, 7, [window] as CFArray)?.takeRetainedValue() as? [Int] ?? []
    print("window \(window) is in spaces:", spaces)
}
for display in displaySpaces(connection)?.takeRetainedValue() as? [[String: Any]] ?? [] {
    let current = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] ?? "?"
    let all = (display["Spaces"] as? [[String: Any]])?.compactMap { $0["ManagedSpaceID"] } ?? []
    print("display \(display["Display Identifier"] ?? "?") shows space \(current); all: \(all)")
}

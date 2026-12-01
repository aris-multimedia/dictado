import AppKit
import CoreGraphics
import DictadoCore

/// Listens to the keyboard system-wide with a Quartz event tap and translates the
/// relevant keys into `HotkeyEvent`s. Requires the Accessibility permission.
///
/// The tap is *active* (not listen-only) so it can swallow Option+Space, which
/// would otherwise type a non-breaking space in the frontmost app.
final class HotkeyMonitor {
    /// Called on the main thread. Returns true if the key event must be swallowed.
    var onEvent: ((HotkeyEvent) -> Bool)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var rightOptionDown = false

    // Virtual key codes (Carbon `kVK_*`).
    private enum KeyCode {
        static let rightOption: Int64 = 61
        static let space: Int64 = 49
        static let escape: Int64 = 53
    }

    /// `NX_DEVICERALTKEYMASK`: set while the *right* Option key is held,
    /// independent of the left one.
    private static let rightOptionMask: UInt64 = 0x40

    var isRunning: Bool { tap != nil }

    /// Returns false if the tap could not be created (Accessibility not granted).
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
                return monitor.handle(type: type, event: event)
            },
            userInfo: refcon
        ) else {
            return false
        }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
        tap = nil
        runLoopSource = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)

        // macOS disables taps that are too slow or when secure input kicks in. Re-enable.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let hotkeyEvent: HotkeyEvent

        switch type {
        case .flagsChanged:
            guard keyCode == KeyCode.rightOption else { return pass }
            let isDown = event.flags.rawValue & Self.rightOptionMask != 0
            guard isDown != rightOptionDown else { return pass }
            rightOptionDown = isDown
            if isDown {
                let others = event.flags.intersection([.maskCommand, .maskControl, .maskShift])
                hotkeyEvent = .triggerDown(otherModifiers: !others.isEmpty)
            } else {
                hotkeyEvent = .triggerUp
            }

        case .keyDown:
            switch keyCode {
            case KeyCode.space: hotkeyEvent = .space
            case KeyCode.escape: hotkeyEvent = .escape
            default: hotkeyEvent = .otherKey
            }

        default:
            return pass
        }

        // The tap's run loop source is on the main run loop, so this runs on the main thread.
        let consume = onEvent?(hotkeyEvent) ?? false
        return consume ? nil : pass
    }
}

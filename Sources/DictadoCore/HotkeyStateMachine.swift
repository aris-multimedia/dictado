import Foundation

/// Input events coming from the keyboard (already filtered to the keys we care about).
public enum HotkeyEvent: Equatable, Sendable {
    /// Right Option went down. `otherModifiers` is true if Cmd, Ctrl or Shift were held.
    case triggerDown(otherModifiers: Bool)
    case triggerUp
    case space
    case escape
    /// Any other key press (e.g. Option+2 to type "@" on a Spanish keyboard).
    case otherKey
    /// Periodic clock tick used to promote a press into push-to-talk.
    case tick
}

/// Side effects the app must perform after each event.
public enum HotkeyAction: Equatable, Sendable {
    /// Start capturing audio, tentatively: the press may still turn out to be a key combo.
    case beginCapture
    /// The capture is confirmed (push-to-talk or hands-free); show the recording UI.
    case confirm(mode: RecordingMode)
    /// Stop recording and transcribe what was captured.
    case finish
    /// Stop recording and throw the audio away.
    case cancel
}

public enum RecordingMode: Equatable, Sendable {
    case pushToTalk
    case handsFree
}

/// Result of feeding one event: the actions to perform and whether the
/// original keyboard event must be swallowed so it does not reach the active app.
public struct HotkeyOutput: Equatable, Sendable {
    public var actions: [HotkeyAction]
    public var consumeEvent: Bool

    public init(actions: [HotkeyAction] = [], consumeEvent: Bool = false) {
        self.actions = actions
        self.consumeEvent = consumeEvent
    }
}

/// Pure state machine for the dictation hotkey.
///
/// Gestures:
/// - Hold right Option: push-to-talk. Recording is confirmed after `holdThreshold`;
///   releasing it finishes the dictation.
/// - Right Option + Space: hands-free. Recording continues after releasing the keys,
///   until right Option is pressed again (or Option + Space).
/// - Escape while recording: cancel.
///
/// On a Spanish Mac keyboard Option is also used to type symbols (Option+2 = "@"),
/// so a press is only *tentative* until the threshold passes without another key.
/// Audio capture starts immediately anyway, so the first word is not lost.
public struct HotkeyStateMachine: Sendable {
    public enum State: Equatable, Sendable {
        case idle
        /// Trigger is down, waiting to know if this is push-to-talk or a key combo.
        case armed(since: Date)
        case pushToTalk
        /// `triggerHeld` tracks the release of the Option+Space that started it.
        case handsFree(triggerHeld: Bool)
        /// Recording already finished; swallow events until the trigger is released.
        case awaitingRelease
    }

    public private(set) var state: State = .idle
    public let holdThreshold: TimeInterval

    public init(holdThreshold: TimeInterval = 0.3) {
        self.holdThreshold = holdThreshold
    }

    public var isRecording: Bool {
        switch state {
        case .armed, .pushToTalk, .handsFree: return true
        case .idle, .awaitingRelease: return false
        }
    }

    public mutating func handle(_ event: HotkeyEvent, now: Date = Date()) -> HotkeyOutput {
        switch (state, event) {

        // MARK: idle
        case (.idle, .triggerDown(let otherModifiers)):
            // Cmd/Ctrl/Shift + Option is someone else's shortcut: stay out of the way.
            guard !otherModifiers else { return HotkeyOutput() }
            state = .armed(since: now)
            return HotkeyOutput(actions: [.beginCapture])

        case (.idle, _):
            return HotkeyOutput()

        // MARK: armed (tentative)
        case (.armed(let since), .tick):
            guard now.timeIntervalSince(since) >= holdThreshold else { return HotkeyOutput() }
            state = .pushToTalk
            return HotkeyOutput(actions: [.confirm(mode: .pushToTalk)])

        case (.armed, .space):
            state = .handsFree(triggerHeld: true)
            return HotkeyOutput(actions: [.confirm(mode: .handsFree)], consumeEvent: true)

        case (.armed, .otherKey):
            // It was a key combo such as Option+2. Let the key through.
            state = .idle
            return HotkeyOutput(actions: [.cancel])

        case (.armed, .triggerUp), (.armed, .escape):
            // A quick tap or an explicit cancel: nothing to transcribe.
            state = .idle
            return HotkeyOutput(actions: [.cancel], consumeEvent: event == .escape)

        case (.armed, .triggerDown):
            return HotkeyOutput()

        // MARK: push-to-talk
        case (.pushToTalk, .triggerUp):
            state = .idle
            return HotkeyOutput(actions: [.finish])

        case (.pushToTalk, .space):
            // Lock into hands-free without stopping the recording.
            state = .handsFree(triggerHeld: true)
            return HotkeyOutput(actions: [.confirm(mode: .handsFree)], consumeEvent: true)

        case (.pushToTalk, .escape):
            state = .awaitingRelease
            return HotkeyOutput(actions: [.cancel], consumeEvent: true)

        case (.pushToTalk, _):
            return HotkeyOutput()

        // MARK: hands-free
        case (.handsFree(true), .triggerUp):
            state = .handsFree(triggerHeld: false)
            return HotkeyOutput()

        case (.handsFree(true), .space):
            return HotkeyOutput(consumeEvent: true)

        case (.handsFree(false), .triggerDown):
            state = .awaitingRelease
            return HotkeyOutput(actions: [.finish])

        case (.handsFree, .escape):
            state = .idle
            return HotkeyOutput(actions: [.cancel], consumeEvent: true)

        case (.handsFree, _):
            return HotkeyOutput()

        // MARK: awaiting release
        case (.awaitingRelease, .triggerUp):
            state = .idle
            return HotkeyOutput()

        case (.awaitingRelease, .space):
            // Option+Space used to stop hands-free: don't type a space.
            return HotkeyOutput(consumeEvent: true)

        case (.awaitingRelease, _):
            return HotkeyOutput()
        }
    }

    /// Forces the machine back to idle, e.g. when the UI cancels or finishes a recording.
    public mutating func reset(triggerStillHeld: Bool = false) {
        state = triggerStillHeld ? .awaitingRelease : .idle
    }
}

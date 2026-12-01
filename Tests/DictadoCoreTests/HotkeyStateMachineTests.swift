import Foundation
import Testing
@testable import DictadoCore

@Suite("Hotkey state machine")
struct HotkeyStateMachineTests {
    let t0 = Date(timeIntervalSince1970: 1_000)

    @Test func holdBeyondThresholdIsPushToTalk() {
        var sm = HotkeyStateMachine(holdThreshold: 0.3)
        #expect(sm.handle(.triggerDown(otherModifiers: false), now: t0).actions == [.beginCapture])
        #expect(sm.handle(.tick, now: t0.addingTimeInterval(0.1)).actions.isEmpty)
        #expect(sm.handle(.tick, now: t0.addingTimeInterval(0.31)).actions == [.confirm(mode: .pushToTalk)])
        #expect(sm.handle(.triggerUp, now: t0.addingTimeInterval(3)).actions == [.finish])
        #expect(sm.state == .idle)
    }

    @Test func quickTapCancels() {
        var sm = HotkeyStateMachine()
        _ = sm.handle(.triggerDown(otherModifiers: false), now: t0)
        #expect(sm.handle(.triggerUp, now: t0.addingTimeInterval(0.1)).actions == [.cancel])
        #expect(sm.state == .idle)
    }

    @Test func optionPlusSymbolKeyIsNotADictation() {
        // Option+2 types "@" on a Spanish keyboard: the key must pass through.
        var sm = HotkeyStateMachine()
        _ = sm.handle(.triggerDown(otherModifiers: false), now: t0)
        let out = sm.handle(.otherKey, now: t0.addingTimeInterval(0.05))
        #expect(out.actions == [.cancel])
        #expect(out.consumeEvent == false)
        #expect(sm.state == .idle)
    }

    @Test func otherModifiersAreIgnored() {
        var sm = HotkeyStateMachine()
        #expect(sm.handle(.triggerDown(otherModifiers: true), now: t0).actions.isEmpty)
        #expect(sm.state == .idle)
    }

    @Test func optionSpaceStartsHandsFreeAndOptionStops() {
        var sm = HotkeyStateMachine()
        _ = sm.handle(.triggerDown(otherModifiers: false), now: t0)
        let space = sm.handle(.space, now: t0.addingTimeInterval(0.1))
        #expect(space.actions == [.confirm(mode: .handsFree)])
        #expect(space.consumeEvent, "Option+Space must not type a non-breaking space")

        // Releasing the keys keeps recording.
        #expect(sm.handle(.triggerUp, now: t0.addingTimeInterval(0.2)).actions.isEmpty)
        #expect(sm.isRecording)
        // Ticks and typing do not stop hands-free mode.
        #expect(sm.handle(.tick, now: t0.addingTimeInterval(5)).actions.isEmpty)

        // Pressing Option again finishes.
        #expect(sm.handle(.triggerDown(otherModifiers: false), now: t0.addingTimeInterval(10)).actions == [.finish])
        #expect(sm.state == .awaitingRelease)
        // Releasing it does not start a new recording.
        #expect(sm.handle(.triggerUp, now: t0.addingTimeInterval(10.1)).actions.isEmpty)
        #expect(sm.state == .idle)
    }

    @Test func optionSpaceAlsoStopsHandsFreeWithoutTypingSpace() {
        var sm = HotkeyStateMachine()
        _ = sm.handle(.triggerDown(otherModifiers: false), now: t0)
        _ = sm.handle(.space, now: t0)
        _ = sm.handle(.triggerUp, now: t0)
        #expect(sm.handle(.triggerDown(otherModifiers: false), now: t0.addingTimeInterval(4)).actions == [.finish])
        #expect(sm.handle(.space, now: t0.addingTimeInterval(4.1)).consumeEvent)
    }

    @Test func pushToTalkCanLockIntoHandsFree() {
        var sm = HotkeyStateMachine(holdThreshold: 0.3)
        _ = sm.handle(.triggerDown(otherModifiers: false), now: t0)
        _ = sm.handle(.tick, now: t0.addingTimeInterval(0.5))
        let out = sm.handle(.space, now: t0.addingTimeInterval(1))
        #expect(out.actions == [.confirm(mode: .handsFree)])
        #expect(out.consumeEvent)
        #expect(sm.handle(.triggerUp, now: t0.addingTimeInterval(1.2)).actions.isEmpty)
        #expect(sm.isRecording)
    }

    @Test func escapeCancelsInEveryRecordingState() {
        var armed = HotkeyStateMachine()
        _ = armed.handle(.triggerDown(otherModifiers: false), now: t0)
        #expect(armed.handle(.escape, now: t0).actions == [.cancel])

        var ptt = HotkeyStateMachine(holdThreshold: 0.3)
        _ = ptt.handle(.triggerDown(otherModifiers: false), now: t0)
        _ = ptt.handle(.tick, now: t0.addingTimeInterval(1))
        let out = ptt.handle(.escape, now: t0.addingTimeInterval(2))
        #expect(out.actions == [.cancel])
        #expect(out.consumeEvent)
        #expect(ptt.handle(.triggerUp, now: t0.addingTimeInterval(3)).actions.isEmpty, "release after cancel must not finish")

        var hf = HotkeyStateMachine()
        _ = hf.handle(.triggerDown(otherModifiers: false), now: t0)
        _ = hf.handle(.space, now: t0)
        _ = hf.handle(.triggerUp, now: t0)
        #expect(hf.handle(.escape, now: t0.addingTimeInterval(2)).actions == [.cancel])
        #expect(hf.state == .idle)
    }

    @Test func idleIgnoresEverythingButTrigger() {
        var sm = HotkeyStateMachine()
        for event: HotkeyEvent in [.space, .escape, .otherKey, .tick, .triggerUp] {
            #expect(sm.handle(event, now: t0) == HotkeyOutput())
        }
        #expect(sm.state == .idle)
    }
}

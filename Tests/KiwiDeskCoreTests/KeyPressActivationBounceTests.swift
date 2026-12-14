import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The last key press's time, as the keyboard tap's stamp reports
/// it to the record: a test moves it by hand.
@MainActor
private final class KeyClock {
    var pressedAt: Date?
}

/// Two windows of two apps in an active Scrolling Space, `other`
/// focused, and `target` placed by the pan at the fixture's start —
/// the state a ⌘Tab lands in right after a focus move (#3914). The
/// ledger runs on the wall clock, so a press can come after the
/// placement.
@MainActor
private func makeFixture() -> (
    core: KiwiCore, target: WindowID, other: WindowID, keys: KeyClock
) {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-key-activation-\(UUID().uuidString)"
        )
    let core = makeTestCore(configDirectory: directory)
    core.tiler.visibleBounds = { _ in
        CGRect(x: 0, y: 25, width: 1440, height: 875)
    }
    for id in 1...2 {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(id)),
                    pid: pid_t(900_100 + id),
                    appName: "App\(id)",
                    frame: CGRect(
                        x: 500 * CGFloat(id - 1),
                        y: 0,
                        width: 400,
                        height: 300
                    )
                )
            )
        )
    }
    let target = WindowID(1)
    let other = WindowID(2)
    let space = core.state.workspaces.space(of: target)!
    _ = core.execute(
        "set_mode",
        args: [.string(space.raw), .string("scrolling")]
    )
    core.wallClock = { Date(timeIntervalSince1970: 1_000) }
    core.tiler.placements.clock = { [unowned core] in
        core.wallClock().timeIntervalSince1970
    }
    core.tiler.placements.forgetAll()
    core.tiler.placements.stamp(
        target,
        target: CGRect(x: 800, y: 100, width: 400, height: 300)
    )
    core.state.workspaces.focus(other, in: space)
    let keys = KeyClock()
    core.pressedActivation.lastKeyPress = { [unowned core] in
        keys.pressedAt.map {
            KeyPressStamp.Reading(
                at: $0.timeIntervalSince1970,
                age: core.wallClock().timeIntervalSince($0)
            )
        }
    }
    return (core, target, other, keys)
}

@MainActor
private func activate(_ core: KiwiCore, _ pid: pid_t) {
    core.noteAppActivation(
        AppActivation(pid: pid, bundleID: nil, launchedAt: nil)
    )
}

@MainActor
private func advance(_ core: KiwiCore, by seconds: TimeInterval) {
    let now = core.wallClock().addingTimeInterval(seconds)
    core.wallClock = { now }
}

@MainActor
private func pressKey(_ core: KiwiCore, _ keys: KeyClock) {
    keys.pressedAt = core.wallClock()
}

/// The fixture's apps: pids no process holds (tests.md).
private let targetPid: pid_t = 900_101
private let otherPid: pid_t = 900_102

/// A ⌘Tab presses no mouse button, so the #3905 escape never saw
/// it, and its report inside the echo window of a pan was bounced
/// (#3914). A key press after the placement is the user's pick; the
/// key that made the placement, an app grabbing the focus with no
/// key, or after another app took the key, is still the bounce.
@Suite("A key-caused activation is no placement bounce (#3914)")
@MainActor
struct KeyPressActivationBounceTests {
    @Test("A ⌘Tab after the pan is honored")
    func commandTabIsHonored() {
        let (core, target, _, keys) = makeFixture()
        advance(core, by: 1.3)
        pressKey(core, keys)
        advance(core, by: 0.04)
        activate(core, targetPid)
        advance(core, by: 0.007)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == target)
    }

    /// The emulator answering the pan the user's focus key made:
    /// that key came before the placement, so it excuses nothing.
    @Test("The key that made the placement is no pick")
    func placingKeyIsNoPick() {
        let (core, target, other, keys) = makeFixture()
        keys.pressedAt = core.wallClock().addingTimeInterval(-0.01)
        advance(core, by: 0.3)
        activate(core, targetPid)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }

    @Test("A self-focus with no key since the pan is distrusted")
    func keylessGrabIsDistrusted() {
        let (core, target, other, _) = makeFixture()
        advance(core, by: 0.9)
        activate(core, targetPid)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }

    @Test("A grab after another app took the key is distrusted")
    func keyTakenByAnotherApp() {
        let (core, target, other, keys) = makeFixture()
        advance(core, by: 0.5)
        pressKey(core, keys)
        advance(core, by: 0.1)
        activate(core, otherPid)
        advance(core, by: 0.2)
        activate(core, targetPid)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }

    @Test("An activation past the key grace is no pick")
    func staleKeyIsNoPick() throws {
        // Inside the echo window, so a red here is the grace, never
        // the placement expiring; the grace covers Spotlight's 0.35 s.
        try #require(
            PressedActivation.keyGrace + 0.3 < PlacementLedger.echoWindow
        )
        #expect(PressedActivation.keyGrace >= 0.35)
        let (core, target, other, keys) = makeFixture()
        advance(core, by: 0.2)
        pressKey(core, keys)
        advance(core, by: PressedActivation.keyGrace + 0.1)
        activate(core, targetPid)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }
}

/// The record's key half alone.
@Suite("PressedActivation key presses (#3914)")
@MainActor
struct PressedActivationKeyTests {
    private let start = Date(timeIntervalSince1970: 0)

    private func record(keyAt: Date?, now: @escaping () -> Date)
        -> PressedActivation
    {
        var record = PressedActivation()
        record.lastKeyPress = {
            keyAt.map {
                KeyPressStamp.Reading(
                    at: $0.timeIntervalSince1970,
                    age: now().timeIntervalSince($0)
                )
            }
        }
        return record
    }

    @Test("A key press binds the first activation only")
    func bindsTheFirst() {
        var now = start + 0.2
        var record = record(keyAt: start, now: { now })
        record.noteActivation(of: 7, now: now)
        now = start + 0.3
        record.noteActivation(of: 8, now: now)
        let pick = record.pick(now: start + 0.4)
        #expect(pick?.pid == 7)
        #expect(pick?.byKey == true)
    }

    @Test("A left press outranks a key press")
    func leftPressOutranks() {
        var record = record(keyAt: start, now: { self.start + 0.2 })
        record.notePress(at: start + 0.1, absorbed: false)
        record.noteActivation(of: 7, now: start + 0.2)
        #expect(record.pick(now: start + 0.3)?.byKey == false)
    }

    @Test("No key press, no pick")
    func noKey() {
        var record = record(keyAt: nil, now: { self.start })
        record.noteActivation(of: 7, now: start)
        #expect(record.pick(now: start + 0.1) == nil)
    }
}

/// The tap's `.pressStamp` consumer: a key-down stamps the time and
/// passes, nothing else stamps.
@Suite("The keyboard tap's press stamp (#3914)")
struct KeyPressStampTapTests {
    private func tap(at time: TimeInterval) -> KeyboardTap {
        KeyboardTap.unstarted(
            consumers: [.pressStamp],
            fire: { _ in },
            clock: { time },
            scheduleLapse: { _, _ in }
        )
    }

    @Test("A key-down stamps and passes")
    func keyDownStamps() throws {
        let tap = tap(at: 5)
        let down = try #require(
            CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)
        )
        #expect(!tap.handledForTesting(.keyDown, down))
        #expect(tap.pressStamp.reading(now: 5.25)?.age == 0.25)
    }

    @Test("A held key's repeats stamp nothing")
    func repeatsDoNotStamp() throws {
        let tap = tap(at: 5)
        let held = try #require(
            CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)
        )
        held.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        #expect(!tap.handledForTesting(.keyDown, held))
        #expect(tap.pressStamp.reading(now: 6) == nil)
    }

    @Test("A key-up or modifier change stamps nothing")
    func othersDoNotStamp() throws {
        let tap = tap(at: 5)
        let up = try #require(
            CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false)
        )
        #expect(!tap.handledForTesting(.keyUp, up))
        #expect(!tap.handledForTesting(.flagsChanged, up))
        #expect(tap.pressStamp.reading(now: 6) == nil)
    }

    @Test("The stamp is listen-only on key-down alone")
    func maskAndOption() {
        #expect(
            KeyboardTapConsumer.pressStamp.mask
                == CGEventMask(1) << CGEventType.keyDown.rawValue
        )
        #expect(!KeyboardTapConsumer.pressStamp.swallows)
        #expect(KeyboardTapConsumer.options([.pressStamp]) == .listenOnly)
    }
}

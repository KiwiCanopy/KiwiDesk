import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The one-press Desktop switch (#3931): macOS's own "Switch to
/// Desktop N" is on only while its press is in flight, and a
/// shortcut the user turned on is never turned off. Every seam is a
/// fake; nothing here posts a key or touches a real shortcut.
@Suite("Desktop key press (#3931)")
@MainActor
struct DesktopKeyPressTests {
    /// The machine's shortcuts, and what was done to them in order.
    @MainActor
    private final class Machine {
        var rows: [Int32: DesktopKeyPress.Shortcut] = [:]
        var acts: [String] = []
        var landings: [@MainActor () -> Void] = []
        var owed: Set<Int> = []
        var logged: [String] = []
        var takesChange = true
        var takesPress = true

        func land() {
            let due = landings
            landings = []
            due.forEach { $0() }
        }

        func landFirst() { landings.removeFirst()() }
    }

    private func make(
        isOn: Bool = false,
        key: UInt16 = 18
    ) -> (DesktopKeyPress, Machine) {
        let machine = Machine()
        for number in 1...17 {
            machine.rows[DesktopKeyPress.hotkeyID(number)] = .init(
                isOn: isOn,
                key: key,
                flags: 0x40000
            )
        }
        let press = DesktopKeyPress()
        press.isAvailable = { true }
        press.read = { machine.rows[$0] }
        press.setOn = { id, on in
            guard machine.takesChange else { return false }
            if on {
                #expect(machine.owed.contains(Int(id) - 117))
            }
            machine.rows[id]?.isOn = on
            machine.acts.append("\(on ? "on" : "off") \(id)")
            return true
        }
        press.readOwed = { machine.owed }
        press.writeOwed = { machine.owed = $0 }
        press.onLog = { machine.logged.append($0) }
        press.post = { _ in
            machine.acts.append("post")
            return machine.takesPress
        }
        press.after = { delay, work in
            #expect(delay == DesktopKeyPress.flight)
            machine.landings.append(work)
        }
        return (press, machine)
    }

    @Test("a shortcut left off is on only around its one press")
    func restoresAfterThePress() {
        let (press, machine) = make()
        #expect(press.press(3, on: "A") == .pressed)
        #expect(machine.acts == ["on 120", "post"])
        machine.land()
        #expect(machine.acts == ["on 120", "post", "off 120"])
    }

    @Test("a shortcut the user turned on stays on")
    func usersShortcutIsKept() {
        let (press, machine) = make(isOn: true)
        #expect(press.press(3, on: "A") == .pressed)
        machine.land()
        press.landAll()
        #expect(machine.acts == ["post"])
    }

    /// The second press reads the shortcut as on, because KiwiDesk's
    /// first press turned it on.
    @Test("a repeat in flight posts nothing and still restores")
    func repeatInFlight() {
        let (press, machine) = make()
        #expect(press.press(3, on: "A") == .pressed)
        #expect(press.press(3, on: "A") == .pressed)
        #expect(machine.acts == ["on 120", "post"])
        machine.land()
        #expect(machine.rows[120]?.isOn == false)
        #expect(press.press(3, on: "A") == .pressed)
        #expect(machine.acts.filter { $0 == "post" }.count == 2)
    }

    /// macOS drops a switch pressed before the last one arrived
    /// (measured 2026-12-15, macOS 27.3).
    @Test("a later press waits for the landing")
    func laterPressIsHeld() {
        let (press, machine) = make()
        #expect(press.press(3, on: "A") == .pressed)
        #expect(press.press(4, on: "A") == .pressed)
        #expect(press.heading(on: "A") == 4)
        #expect(machine.acts == ["on 120", "post"])
        machine.land()
        #expect(
            machine.acts
                == ["on 120", "post", "off 120", "on 121", "post"]
        )
        machine.land()
        #expect(machine.rows[121]?.isOn == false)
        #expect(machine.landings.isEmpty)
        #expect(press.heading(on: "A") == nil)
    }

    @Test("only the newest held press of a screen is sent")
    func newestHeldWins() {
        let (press, machine) = make()
        for number in [3, 4, 5, 6] {
            #expect(press.press(number, on: "A") == .pressed)
        }
        machine.land()
        machine.land()
        #expect(machine.landings.isEmpty)
        #expect(
            machine.acts.filter { $0.hasPrefix("on") }
                == ["on 120", "on 123"]
        )
    }

    /// 3, 4, 3 inside one flight: the press in flight is already the
    /// one the user ended on.
    @Test("going back to the press in flight sends nothing more")
    func backInFlight() {
        let (press, machine) = make()
        for number in [3, 4, 3] {
            #expect(press.press(number, on: "A") == .pressed)
        }
        #expect(press.heading(on: "A") == 3)
        machine.land()
        #expect(machine.acts == ["on 120", "post", "off 120"])
        #expect(machine.landings.isEmpty)
        #expect(machine.owed.isEmpty)
    }

    @Test("each screen keeps its own held press, oldest first")
    func heldPerScreen() {
        let (press, machine) = make()
        #expect(press.press(2, on: "A") == .pressed)
        #expect(press.press(4, on: "B") == .pressed)
        #expect(press.press(1, on: "A") == .pressed)
        #expect(press.heading(on: "A") == 1)
        #expect(press.heading(on: "B") == 4)
        for _ in 0..<3 { machine.land() }
        #expect(
            machine.acts.filter { $0.hasPrefix("on") }
                == ["on 119", "on 121", "on 118"]
        )
        #expect(machine.landings.isEmpty)
    }

    @Test("a held press macOS refuses is logged, and the next is sent")
    func refusedHeldPress() {
        let (press, machine) = make()
        #expect(press.press(2, on: "A") == .pressed)
        #expect(press.press(4, on: "B") == .pressed)
        #expect(press.press(1, on: "A") == .pressed)
        machine.rows[121]?.key = DesktopKeyPress.Shortcut.noKey
        machine.land()
        #expect(machine.logged.count == 1)
        #expect(machine.rows[118]?.isOn == true)
    }

    /// The old landing would end the new press early.
    @Test("a landing from before a stop leaves a new press alone")
    func staleLanding() {
        let (press, machine) = make()
        #expect(press.press(3, on: "A") == .pressed)
        press.landAll()
        #expect(press.press(3, on: "A") == .pressed)
        machine.landFirst()
        #expect(machine.rows[120]?.isOn == true)
        machine.land()
        #expect(machine.rows[120]?.isOn == false)
    }

    @Test("a refused turn-off stays owed until one is taken")
    func refusedTurnOffIsOwed() {
        let (press, machine) = make()
        #expect(press.press(3, on: "A") == .pressed)
        machine.takesChange = false
        machine.land()
        #expect(machine.owed == [3])
        #expect(machine.logged.count == 1)
        machine.takesChange = true
        press.landAll()
        #expect(machine.rows[120]?.isOn == false)
        #expect(machine.owed.isEmpty)
    }

    /// The next launch reads the shortcut as on, so only the record
    /// says it was never the user's.
    @Test("a launch turns off what a killed run left on")
    func paysAKilledRun() {
        let (press, machine) = make()
        #expect(press.press(3, on: "A") == .pressed)
        let next = DesktopKeyPress()
        next.readOwed = { machine.owed }
        next.writeOwed = { machine.owed = $0 }
        next.setOn = press.setOn
        next.payOwed()
        #expect(machine.rows[120]?.isOn == false)
        #expect(machine.rows[121]?.isOn == false)
        #expect(machine.acts == ["on 120", "post", "off 120"])
        #expect(machine.owed.isEmpty)
    }

    @Test("a Desktop past 16 is refused, 16 itself is not")
    func range() {
        let (press, machine) = make()
        #expect(press.press(17, on: "A") == .outOfRange)
        #expect(press.press(0, on: "A") == .outOfRange)
        #expect(machine.acts.isEmpty)
        #expect(press.press(16, on: "A") == .pressed)
        #expect(machine.acts == ["on 133", "post"])
    }

    @Test("a shortcut with no keys is refused untouched")
    func clearedKeys() {
        let (press, machine) = make(key: DesktopKeyPress.Shortcut.noKey)
        #expect(press.press(3, on: "A") == .noKeys)
        #expect(machine.acts.isEmpty)
    }

    @Test("a refused call leaves nothing on and nothing in flight")
    func refusals() {
        let (press, machine) = make()
        machine.takesPress = false
        #expect(press.press(3, on: "A") == .unavailable)
        #expect(machine.acts == ["on 120", "post", "off 120"])
        machine.takesPress = true
        machine.takesChange = false
        #expect(press.press(3, on: "A") == .unavailable)
        #expect(machine.acts.count == 3)
        #expect(machine.owed.isEmpty)
        press.isAvailable = { false }
        machine.takesChange = true
        #expect(press.press(3, on: "A") == .unavailable)
        #expect(machine.acts.count == 3)
    }

    @Test("a stop restores at once, and the late landing is inert")
    func stopRestores() {
        let (press, machine) = make()
        #expect(press.press(3, on: "A") == .pressed)
        #expect(press.press(4, on: "A") == .pressed)
        press.landAll()
        #expect(machine.acts == ["on 120", "post", "off 120"])
        #expect(press.heading(on: "A") == nil)
        machine.land()
        #expect(machine.acts.count == 3)
    }

    @Test("a core's stop ends a press in flight")
    func coreStopRestores() {
        let core = makeTestCore()
        let machine = Machine()
        machine.rows[120] = .init(isOn: false, key: 20, flags: 0)
        let press = core.desktopMemory.keyPress
        press.isAvailable = { true }
        press.read = { machine.rows[$0] }
        press.setOn = { id, on in
            machine.rows[id]?.isOn = on
            return true
        }
        press.post = { _ in true }
        press.after = { _, _ in }
        #expect(press.press(3, on: "A") == .pressed)
        #expect(machine.rows[120]?.isOn == true)
        core.stop()
        #expect(machine.rows[120]?.isOn == false)
    }

    /// Built, never posted.
    @Test("the press carries the shortcut's keys alone, marked ours")
    func eventsAreTagged() throws {
        let events = DesktopKeyPress.events(
            for: .init(isOn: true, key: 20, flags: 0xC_0001)
        )
        #expect(events.map(\.type) == [.keyDown, .keyUp])
        for event in events {
            #expect(DesktopKeyPress.posted(event))
            #expect(
                event.getIntegerValueField(.keyboardEventKeycode) == 20
            )
            #expect(
                event.flags.intersection([
                    .maskControl, .maskAlternate, .maskShift, .maskCommand,
                ]) == [.maskControl, .maskAlternate]
            )
        }
        let users = try #require(
            CGEvent(keyboardEventSource: nil, virtualKey: 20, keyDown: true)
        )
        #expect(!DesktopKeyPress.posted(users))
    }

    /// The same chord from the user is taken, so only the mark keeps
    /// the press from answering a KiwiDesk shortcut on those keys.
    @Test("the keyboard tap lets the press through")
    func tapLetsThePressThrough() throws {
        let tap = KeyboardTap.unstarted(
            consumers: [.sides],
            fire: { _ in },
            clock: { 0 },
            scheduleLapse: { _, _ in }
        )
        tap.setRows(
            KeyboardTapRows(sides: [
                SideTapRow(keyCode: 20, modifiers: .control, id: 1)
            ])
        )
        let users = try #require(
            CGEvent(keyboardEventSource: nil, virtualKey: 20, keyDown: true)
        )
        users.flags = .maskControl
        #expect(tap.handledForTesting(.keyDown, users))
        let ours = try #require(
            DesktopKeyPress.events(
                for: .init(isOn: true, key: 20, flags: 0x40000)
            ).first
        )
        #expect(!tap.handledForTesting(.keyDown, ours))
    }
}

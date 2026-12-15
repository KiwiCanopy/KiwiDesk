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
        #expect(press.press(3) == .pressed)
        #expect(machine.acts == ["on 120", "post"])
        machine.land()
        #expect(machine.acts == ["on 120", "post", "off 120"])
    }

    @Test("a shortcut the user turned on stays on")
    func usersShortcutIsKept() {
        let (press, machine) = make(isOn: true)
        #expect(press.press(3) == .pressed)
        machine.land()
        press.landAll()
        #expect(machine.acts == ["post"])
    }

    /// The second press reads the shortcut as on, because KiwiDesk's
    /// first press turned it on.
    @Test("a repeat in flight posts nothing and still restores")
    func repeatInFlight() {
        let (press, machine) = make()
        #expect(press.press(3) == .pressed)
        #expect(press.press(3) == .pressed)
        #expect(machine.acts == ["on 120", "post"])
        machine.land()
        #expect(machine.rows[120]?.isOn == false)
        #expect(press.press(3) == .pressed)
        #expect(machine.acts.filter { $0 == "post" }.count == 2)
    }

    @Test("two Desktops in flight each restore their own shortcut")
    func overlappingPresses() {
        let (press, machine) = make()
        #expect(press.press(3) == .pressed)
        #expect(press.press(4) == .pressed)
        machine.land()
        #expect(machine.rows[120]?.isOn == false)
        #expect(machine.rows[121]?.isOn == false)
    }

    /// 3, 4, 3 inside one flight: the last press is the user's, and
    /// the first one's landing must not turn its shortcut off.
    @Test("going back in flight presses again")
    func backInFlight() {
        let (press, machine) = make()
        for number in [3, 4, 3] {
            #expect(press.press(number) == .pressed)
        }
        #expect(machine.acts.filter { $0 == "post" }.count == 3)
        machine.landFirst()
        #expect(machine.rows[120]?.isOn == true)
        machine.land()
        #expect(machine.rows[120]?.isOn == false)
        #expect(machine.rows[121]?.isOn == false)
        #expect(machine.owed.isEmpty)
    }

    @Test("a refused turn-off stays owed until one is taken")
    func refusedTurnOffIsOwed() {
        let (press, machine) = make()
        #expect(press.press(3) == .pressed)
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
        #expect(press.press(3) == .pressed)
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

    /// No test core starts, so the launch's call is read in source,
    /// ahead of the config that could press.
    @Test("start pays it before the config loads")
    func startPays() throws {
        let source = try String(
            contentsOf: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .appendingPathComponent(
                    "../../Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
                ),
            encoding: .utf8
        )
        let start = try #require(source.range(of: "public func start()"))
        let body = source[start.upperBound...]
        let pay = try #require(
            body.range(of: "\n        desktopMemory.keyPress.payOwed()\n")
        )
        let load = try #require(body.range(of: "\n        loadConfig()\n"))
        #expect(pay.lowerBound < load.lowerBound)
    }

    /// A second press object keeps its own record of what it owes,
    /// and a second setter keeps none.
    @Test("one press is built, and one file sets a shortcut")
    func onePressOneSetter() throws {
        let core = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../Sources/KiwiDeskCore")
            .standardizedFileURL
        let files = try #require(
            FileManager.default.enumerator(
                at: core,
                includingPropertiesForKeys: nil
            )
        )
        .compactMap { $0 as? URL }
        .filter { $0.pathExtension == "swift" }
        func holding(_ needle: String) throws -> [String] {
            try files.filter {
                try String(contentsOf: $0, encoding: .utf8)
                    .contains(needle)
            }
            .map(\.lastPathComponent)
        }
        #expect(try holding("DesktopKeyPress()") == ["DesktopMemory.swift"])
        #expect(
            try holding("SkyLight.setSymbolicHotkey(")
                == ["DesktopKeyPress.swift"]
        )
    }

    @Test("a Desktop past 16 is refused, 16 itself is not")
    func range() {
        let (press, machine) = make()
        #expect(press.press(17) == .outOfRange)
        #expect(press.press(0) == .outOfRange)
        #expect(machine.acts.isEmpty)
        #expect(press.press(16) == .pressed)
        #expect(machine.acts == ["on 133", "post"])
    }

    @Test("a shortcut with no keys is refused untouched")
    func clearedKeys() {
        let (press, machine) = make(key: DesktopKeyPress.Shortcut.noKey)
        #expect(press.press(3) == .noKeys)
        #expect(machine.acts.isEmpty)
    }

    @Test("a refused call leaves nothing on and nothing in flight")
    func refusals() {
        let (press, machine) = make()
        machine.takesPress = false
        #expect(press.press(3) == .unavailable)
        #expect(machine.acts == ["on 120", "post", "off 120"])
        machine.takesPress = true
        machine.takesChange = false
        #expect(press.press(3) == .unavailable)
        #expect(machine.acts.count == 3)
        #expect(machine.owed.isEmpty)
        press.isAvailable = { false }
        machine.takesChange = true
        #expect(press.press(3) == .unavailable)
        #expect(machine.acts.count == 3)
    }

    @Test("a stop restores at once, and the late landing is inert")
    func stopRestores() {
        let (press, machine) = make()
        #expect(press.press(3) == .pressed)
        press.landAll()
        #expect(machine.acts == ["on 120", "post", "off 120"])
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
        #expect(press.press(3) == .pressed)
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

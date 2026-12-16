import Carbon.HIToolbox
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// ⌘⇥, ⇧⌘⇥ and ⌘Space (#3136): macOS answers them before a Carbon
/// hotkey, so an ordinary row on one rides the keyboard tap, and
/// only while a row, KiwiHub or a recorder asks.
@Suite("The chords taken from macOS (#3136)", .serialized)
@MainActor
struct MacOSChordTests {
    private final class Fired: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: [UInt32] = []
        var ids: [UInt32] { lock.withLock { stored } }
        func append(_ id: UInt32) { lock.withLock { stored.append(id) } }
    }

    private func combo(_ text: String) throws -> KeyCombo {
        try #require(KeyCombo.parse(text))
    }

    private func event(
        _ code: Int,
        _ flags: CGEventFlags,
        down: Bool = true,
        repeated: Bool = false
    ) throws -> CGEvent {
        let event = try #require(
            CGEvent(
                keyboardEventSource: nil,
                virtualKey: CGKeyCode(code),
                keyDown: down
            )
        )
        event.flags = flags
        if repeated {
            event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        }
        return event
    }

    @Test("nothing is taken until a row asks, and only its chord")
    func onlyTheBoundChord() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("alt+tab"), ref: 1)
        #expect(rig.rows.isEmpty)
        #expect(rig.taps.allSatisfy { $0.consumers == [.pressStamp] })
        rig.manager.bind(try combo("cmd+tab"), ref: 2)
        #expect(rig.taken == [MacOSChords.switcher])
        #expect(
            rig.registrar.live.values.map(\.self) == [try combo("alt+tab")]
        )
        #expect(rig.manager.sideTapStatus == .running)
    }

    @Test("sides off: a sided row answers either key, a second is refused")
    func sidedRowsCollapse() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("lcmd+tab"), ref: 1)
        #expect(rig.rows.map(\.modifiers) == [.command])
        rig.manager.bind(try combo("rcmd+tab"), ref: 2)
        #expect(rig.rows.count == 1)
        #expect(rig.manager.activationFailures.count == 1)
        #expect(rig.registrar.live.isEmpty)
        rig.manager.modifierSides = true
        #expect(rig.rows.count == 2)
        #expect(rig.manager.activationFailures.isEmpty)
    }

    /// The tap's own half: a held ⇥ fires once and stays swallowed,
    /// and everything else, ⌘'s release included, goes on.
    @Test("the tap swallows its chord alone")
    func tapPassesTheRest() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("cmd+tab"), ref: 1)
        rig.manager.bind(try combo("cmd+space"), ref: 2)
        let fired = Fired()
        let tap = KeyboardTap.unstarted(
            consumers: [.sides, .pressStamp],
            fire: { fired.append($0) },
            clock: { 0 },
            scheduleLapse: { _, _ in }
        )
        tap.setRows(KeyboardTapRows(sides: rig.rows))
        let cmd = CGEventFlags.maskCommand
        #expect(tap.handledForTesting(.keyDown, try event(kVK_Tab, cmd)))
        for _ in 0..<3 {
            let held = try event(kVK_Tab, cmd, repeated: true)
            #expect(tap.handledForTesting(.keyDown, held))
        }
        #expect(fired.ids.count == 1)
        let passed: [(CGEventType, CGEvent)] = [
            (.flagsChanged, try event(kVK_Command, [], down: false)),
            (.keyUp, try event(kVK_Tab, cmd, down: false)),
            (.keyDown, try event(kVK_Tab, [])),
            (.keyDown, try event(kVK_Tab, [cmd, .maskShift])),
            (.keyDown, try event(kVK_Tab, [cmd, .maskAlternate])),
            (.keyDown, try event(kVK_ANSI_Grave, cmd)),
            (.keyDown, try event(kVK_Space, [])),
            (.keyDown, try event(kVK_Space, [cmd, .maskAlternate])),
            (.keyDown, try event(kVK_ANSI_A, [])),
            (.keyDown, try event(kVK_ANSI_C, cmd)),
        ]
        for (type, event) in passed {
            #expect(!tap.handledForTesting(type, event))
        }
        #expect(fired.ids.count == 1)
        #expect(tap.handledForTesting(.keyDown, try event(kVK_Space, cmd)))
        #expect(fired.ids.count == 2)
    }

    @Test("stopping hands macOS its chords back, starting takes them")
    func stopYields() throws {
        let rig = MacOSChordRig()
        rig.manager.modifierSides = true
        rig.manager.bind(try combo("cmd+tab"), ref: 1)
        rig.manager.bind(try combo("rcmd+space"), ref: 2)
        rig.manager.bind(try combo("rcmd+h"), ref: 3)
        rig.manager.yieldMacOSChords()
        // The general case is left alone: only macOS's chords go.
        #expect(rig.taken == [try combo("cmd+h")])
        rig.manager.takeBackChord(MacOSChords.switcherBack)
        rig.manager.activate(rig.manager.currentLayer)
        #expect(rig.taken == [try combo("cmd+h")])
        let old = rig.taps.last
        rig.manager.retryKeyboardTap()
        #expect(old?.stopped == true)
        #expect(rig.taken.isSuperset(of: MacOSChords.all))
    }

    @Test("a core's stop yields, its start takes back")
    func coreStopYields() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-chords-\(UUID().uuidString)")
        )
        var tap: FakeKeyboardTap?
        core.keys.makeKeyboardTap = { consumers, fire, _ in
            tap = FakeKeyboardTap(consumers, fire)
            return tap
        }
        // A load before Start Tiling takes nothing.
        core.keys.bind(MacOSChords.switcher, ref: 1)
        #expect(tap?.rows.isEmpty != false)
        core.keys.retryKeyboardTap()
        #expect(tap?.rows.count == 1)
        core.stop()
        #expect(tap?.rows.isEmpty == true || tap?.stopped == true)
        #expect(core.keys.macOSChords.yielded)
        core.keys.retryKeyboardTap()
        #expect(!core.keys.macOSChords.yielded)
        #expect(tap?.rows.count == 1)
    }

    @Test("a refused tap leaves the row to Carbon and says so")
    func refusedFallsBack() throws {
        let rig = MacOSChordRig()
        rig.grant = false
        rig.manager.bind(try combo("cmd+space"), ref: 1)
        #expect(rig.manager.sideTapStatus == .refused)
        #expect(
            rig.registrar.live.values.map(\.self) == [MacOSChords.spotlight]
        )
    }

    /// Only the rowless stamp's refusal asks again for a row: the
    /// tap that row gets clears it.
    @Test("a tap granted to a row ends an earlier refusal")
    func grantEndsTheRefusal() throws {
        let rig = MacOSChordRig()
        rig.grant = false
        rig.manager.bind(try combo("alt+tab"), ref: 1)
        #expect(rig.manager.tapIsRefused)
        rig.grant = true
        rig.manager.bind(try combo("cmd+tab"), ref: 2)
        #expect(rig.taken == [MacOSChords.switcher])
        #expect(!rig.manager.tapIsRefused)
    }

    /// A Carbon row on ⌘Space works while Spotlight's shortcut is
    /// off, in a password field too, so it stays one until then.
    @Test("⌘Space follows Spotlight's own shortcut while KiwiDesk runs")
    func spotlightDecidesTheDoor() throws {
        let rig = MacOSChordRig()
        rig.spotlight = SymbolicHotkeyEntry(enabled: false)
        rig.manager.bind(try combo("cmd+space"), ref: 1)
        rig.manager.bind(try combo("cmd+tab"), ref: 2)
        #expect(rig.taken == [MacOSChords.switcher])
        #expect(
            rig.registrar.live.values.map(\.self) == [MacOSChords.spotlight]
        )
        rig.spotlight = nil
        rig.manager.recheckSpotlight()
        #expect(rig.taken == [MacOSChords.switcher, MacOSChords.spotlight])
        #expect(rig.registrar.live.isEmpty)
        let handed = rig.taps.last?.handed
        rig.manager.recheckSpotlight()
        #expect(rig.taps.last?.handed == handed)
        rig.spotlight = SymbolicHotkeyEntry(enabled: false)
        rig.manager.recheckSpotlight()
        #expect(rig.taken == [MacOSChords.switcher])
        #expect(rig.registrar.live.count == 1)
        // Moved to another chord, it no longer answers ⌘Space.
        rig.spotlight = SymbolicHotkeyEntry(
            enabled: true,
            combo: try combo("alt+space")
        )
        rig.manager.recheckSpotlight()
        #expect(rig.taken == [MacOSChords.switcher])
        // KiwiHub's back key re-arms the tap alone: a change since
        // the last arming still moves the row's Carbon half.
        rig.spotlight = nil
        rig.manager.takeBackChord(MacOSChords.switcherBack)
        #expect(rig.taken == MacOSChords.all)
        #expect(rig.registrar.live.isEmpty)
    }
}

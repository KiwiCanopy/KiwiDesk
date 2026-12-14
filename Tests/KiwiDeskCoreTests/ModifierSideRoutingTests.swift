import Testing

@testable import KiwiDeskCore

/// A registrar that refuses a second registration of one Carbon
/// chord, as `RegisterEventHotKey` does inside one process.
@MainActor
private final class CarbonLikeRegistrar: HotkeyRegistrar {
    private(set) var live: [UInt32: (code: UInt32, mask: UInt32)] = [:]
    private var nextID: UInt32 = 1

    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        let mask = modifiers.carbonMask
        guard !live.values.contains(where: { $0 == (keyCode, mask) })
        else { return nil }
        defer { nextID += 1 }
        live[nextID] = (keyCode, mask)
        return nextID
    }

    func unregister(id: UInt32) { live[id] = nil }
}

/// Which rows the side tap answers (#2601): none while the switch
/// is off, where a sided shortcut is a Carbon hotkey either-side;
/// with it on, every row on a chord a sided row names, and no tap
/// at all while no sided row exists.
@Suite("Modifier side routing (#2601)", .serialized)
@MainActor
struct ModifierSideRoutingTests {
    private struct Rig {
        let manager: KeybindingManager
        let registrar: CarbonLikeRegistrar
        var taps: [FakeKeyboardTap] = []
    }

    private func rig() -> (
        KeybindingManager, CarbonLikeRegistrar, () -> FakeKeyboardTap?
    ) {
        let registrar = CarbonLikeRegistrar()
        let manager = KeybindingManager(registrar: registrar)
        manager.onLog = { _ in }
        var made: [FakeKeyboardTap] = []
        manager.makeKeyboardTap = { consumers, _, _ in
            let tap = FakeKeyboardTap(consumers)
            made.append(tap)
            return tap
        }
        return (manager, registrar, { made.last })
    }

    private func combo(_ text: String) throws -> KeyCombo {
        try #require(KeyCombo.parse(text))
    }

    @Test("off: a sided row is a Carbon hotkey either-side, no tap")
    func offIsCarbon() throws {
        let (manager, registrar, tap) = rig()
        manager.bind(try combo("rcmd+h"), ref: 1)
        #expect(registrar.live.count == 1)
        #expect(
            registrar.live.values.first?.mask
                == HotkeyModifiers.command.rawValue
        )
        #expect(tap()?.consumers == [.pressStamp])
        #expect(manager.sideTapStatus == .off)
    }

    @Test("off: two rows collapsing onto one chord, the second refused")
    func offCollapses() throws {
        let (manager, _, _) = rig()
        manager.bind(try combo("lcmd+h"), ref: 1)
        manager.bind(try combo("rcmd+h"), ref: 2)
        #expect(manager.activationFailures.count == 1)
        let (other, _, _) = rig()
        other.bind(try combo("cmd+h"), ref: 1)
        other.bind(try combo("rcmd+h"), ref: 2)
        #expect(other.activationFailures.count == 1)
    }

    @Test("on: the sided chord's rows go to the tap, the rest to Carbon")
    func onRoutes() throws {
        let (manager, registrar, tap) = rig()
        manager.bind(try combo("rcmd+h"), ref: 1)
        manager.bind(try combo("cmd+h"), ref: 2)
        manager.bind(try combo("cmd+j"), ref: 3)
        manager.modifierSides = true
        let rows = try #require(tap()).rows
        #expect(
            Set(rows.map(\.modifiers)) == [
                try combo("rcmd+h").modifiers, try combo("cmd+h").modifiers,
            ]
        )
        #expect(registrar.live.count == 1)
        #expect(manager.activationFailures.isEmpty)
        #expect(manager.sideTapStatus == .running)
    }

    @Test("on with no sided row: the stamp tap alone")
    func onWithoutSidesStampsOnly() throws {
        let (manager, registrar, tap) = rig()
        manager.bind(try combo("cmd+h"), ref: 1)
        manager.modifierSides = true
        #expect(tap()?.consumers == [.pressStamp])
        #expect(registrar.live.count == 1)
    }

    @Test("suspending empties the tap; turning it off stops it")
    func offStopsTheTap() throws {
        let (manager, registrar, tap) = rig()
        manager.bind(try combo("rcmd+h"), ref: 1)
        manager.modifierSides = true
        let live = try #require(tap())
        manager.suspend()
        #expect(live.rows.isEmpty)
        manager.resume()
        #expect(tap() === live)
        #expect(!live.rows.isEmpty)
        manager.modifierSides = false
        #expect(live.stopped)
        #expect(registrar.live.count == 1)
        #expect(manager.sideTapStatus == .off)
    }

    @Test("a refused tap falls back to Carbon and is asked once")
    func refusedTapFallsBack() throws {
        let (manager, registrar, _) = rig()
        var asked = 0
        manager.makeKeyboardTap = { _, _, _ in
            asked += 1
            return nil
        }
        var changes = 0
        manager.onSideTapStatusChange = { changes += 1 }
        manager.bind(try combo("cmd+h"), ref: 1)
        manager.modifierSides = true
        manager.bind(try combo("rcmd+h"), ref: 2)
        manager.bind(try combo("cmd+j"), ref: 3)
        #expect(manager.sideTapStatus == .refused)
        // The rowless stamp tap asks at the bind and again when the
        // switch moves (#3914); the sided row still asks, and that
        // refusal holds.
        #expect(asked == 3)
        #expect(changes >= 1)
        // cmd+h and cmd+j on Carbon; rcmd+h collapses and fails.
        #expect(registrar.live.count == 2)
        #expect(manager.activationFailures == [try combo("rcmd+h")])
        manager.modifierSides = false
        manager.modifierSides = true
        #expect(asked == 5)
        // The grant's door asks again too, and only after a refusal.
        manager.retryKeyboardTap()
        #expect(asked == 6)
        var live: FakeKeyboardTap?
        manager.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            live = tap
            return tap
        }
        manager.retryKeyboardTap()
        #expect(manager.sideTapStatus == .running)
        // With no refusal standing, a retry re-arms nothing.
        let handed = try #require(live).handed
        manager.retryKeyboardTap()
        manager.retryKeyboardTap()
        #expect(live?.handed == handed)
        #expect(manager.sideTapStatus == .running)
    }

    @Test("a refused tap's keypad digit falls back with its twin")
    func refusedKeypadTwin() throws {
        let (manager, registrar, _) = rig()
        manager.makeKeyboardTap = { _, _, _ in nil }
        manager.bind(try combo("rcmd+1"), ref: 1)
        manager.modifierSides = true
        let row = try combo("rcmd+1").keyCode
        let twin = try #require(KeypadKeys.keypadTwin(of: row))
        #expect(Set(registrar.live.values.map(\.code)) == [row, twin])
    }

    @Test("a keypad digit's twin rides the tap too")
    func keypadTwin() throws {
        let (manager, _, tap) = rig()
        manager.bind(try combo("rcmd+1"), ref: 1)
        manager.modifierSides = true
        let codes = Set(try #require(tap()).rows.map(\.keyCode))
        let row = try combo("rcmd+1").keyCode
        let twin = try #require(KeypadKeys.keypadTwin(of: row))
        #expect(codes == [row, twin])
    }
}

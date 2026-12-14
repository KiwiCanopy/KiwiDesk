import Carbon.HIToolbox
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The Desktop overview's ⌃↩ (#3761): macOS answers ⌃↩ as "Show
/// contextual menu" before the panel sees it, so while the overview
/// is key the side tap takes the chord, and only then.
@Suite("KiwiHub's follow chord rides the side tap (#3761)", .serialized)
struct KiwiHubFollowChordTests {
    private final class Fired: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: [UInt32] = []
        var ids: [UInt32] { lock.withLock { stored } }
        func append(_ id: UInt32) { lock.withLock { stored.append(id) } }
    }

    private static func hub(_ side: KiwiHubSide?) -> OwnKeyWindowReading {
        OwnKeyWindowReading(
            number: 3,
            isDialog: false,
            floatsOverWindows: true,
            isKiwiHub: true,
            kiwiHubSide: side
        )
    }

    private func key(_ flags: CGEventFlags) throws -> CGEvent {
        let event = try #require(
            CGEvent(
                keyboardEventSource: nil,
                virtualKey: CGKeyCode(kVK_Return),
                keyDown: true
            )
        )
        event.flags = flags
        return event
    }

    @Test("the overview's hold is read off the key window's side")
    func holdReadsTheSide() {
        #expect(ModifierTapHold(Self.hub(.desktops)) == .kiwiHubDesktops)
        #expect(ModifierTapHold(Self.hub(.windows)) == .kiwiHub)
        #expect(ModifierTapHold(Self.hub(nil)) == .kiwiHub)
        var peek = Self.hub(.desktops)
        peek.isKiwiHub = false
        #expect(ModifierTapHold(peek) == .all)
        #expect(ModifierTapHold.kiwiHubDesktops.takesFollowChord)
        #expect(!ModifierTapHold.kiwiHub.takesFollowChord)
    }

    @Test("the tap swallows ⌃↩ alone and fires the follow id")
    func tapTakesTheChord() throws {
        let fired = Fired()
        let tap = KeyboardTap.unstarted(
            consumers: [.sides],
            fire: { fired.append($0) },
            clock: { 0 },
            scheduleLapse: { _, _ in }
        )
        tap.setRows(
            KeyboardTapRows(sides: [
                SideTapRow(
                    keyCode: UInt32(kVK_Return),
                    modifiers: .control,
                    id: KeyboardTap.kiwiHubFollowID
                )
            ])
        )
        #expect(tap.handledForTesting(.keyDown, try key(.maskControl)))
        #expect(
            !tap.handledForTesting(
                .keyDown,
                try key([.maskControl, .maskAlternate])
            )
        )
        #expect(!tap.handledForTesting(.keyDown, try key([])))
        #expect(fired.ids == [KeyboardTap.kiwiHubFollowID])
    }

    /// With no other row the overview alone builds the tap, which
    /// goes with it; the hook hears a fire only under the hold.
    @Test("the manager arms the chord while the overview is key")
    @MainActor
    func managerArmsUnderTheHold() {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-follow-\(UUID().uuidString)")
        )
        var made: [FakeKeyboardTap] = []
        core.keys.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            made.append(tap)
            return tap
        }
        var heard = 0
        core.keys.onKiwiHubFollow = { heard += 1 }
        var reading: OwnKeyWindowReading? = Self.hub(.windows)
        core.eventLoop.ownKeyWindow = { reading }
        core.ownKeyWindowDidChange()
        // Only the press stamp (#3914) until the Desktops side.
        #expect(made.allSatisfy { $0.consumers == [.pressStamp] })
        reading = Self.hub(.desktops)
        core.kiwiHubSideDidChange()
        let tap = made.last
        #expect(tap?.consumers == [.sides, .pressStamp])
        #expect(
            tap?.rows == [
                SideTapRow(
                    keyCode: UInt32(kVK_Return),
                    modifiers: .control,
                    id: KeyboardTap.kiwiHubFollowID
                )
            ]
        )
        core.keys.tapFire(KeyboardTap.kiwiHubFollowID)
        #expect(heard == 1)
        reading = Self.hub(.windows)
        core.kiwiHubSideDidChange()
        #expect(tap?.stopped == true)
        core.keys.tapFire(KeyboardTap.kiwiHubFollowID)
        #expect(heard == 1)
    }

    /// A shortcut on ⌃↩ runs instead, as on every KiwiHub key
    /// (`kiwihub.set_key`), so the tap takes no follow row then.
    @Test("a layer binding ⌃↩ keeps its chord")
    @MainActor
    func bindingWins() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-follow-\(UUID().uuidString)")
        )
        var made: [FakeKeyboardTap] = []
        core.keys.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            made.append(tap)
            return tap
        }
        core.eventLoop.ownKeyWindow = { Self.hub(.desktops) }
        core.ownKeyWindowDidChange()
        #expect(core.keys.modifierTapHold.takesFollowChord)
        let armed = try #require(made.last)
        #expect(armed.rows.map(\.id) == [KeyboardTap.kiwiHubFollowID])
        core.keys.bind(try #require(KeyCombo.parse("ctrl+return")), ref: 1)
        let ids = made.last?.stopped == true ? [] : made.last?.rows.map(\.id)
        #expect(ids?.contains(KeyboardTap.kiwiHubFollowID) == false)
    }

    /// The recorder suspends the keys; a re-arm while suspended
    /// takes no follow row, or ⌃↩ never reaches the recorder.
    @Test("a suspended manager arms no follow row")
    @MainActor
    func suspendedArmsNothing() {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-follow-\(UUID().uuidString)")
        )
        var made: [FakeKeyboardTap] = []
        core.keys.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            made.append(tap)
            return tap
        }
        core.eventLoop.ownKeyWindow = { Self.hub(.desktops) }
        core.ownKeyWindowDidChange()
        #expect(made.last?.rows.isEmpty == false)
        core.keys.suspend()
        core.keys.activate(core.keys.currentLayer)
        let tap = made.last
        #expect(tap?.rows.isEmpty == true || tap?.stopped == true)
    }

    /// With sides told apart a sided ⌃↩ rides the tap and wins its
    /// own side, so the follow stays armed for the other.
    @Test("a sided ⌃↩ leaves the follow its other side")
    @MainActor
    func sidedBindingKeepsTheOtherSide() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-follow-\(UUID().uuidString)")
        )
        var made: [FakeKeyboardTap] = []
        core.keys.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            made.append(tap)
            return tap
        }
        core.keys.modifierSides = true
        core.keys.bind(try #require(KeyCombo.parse("rctrl+return")), ref: 1)
        core.eventLoop.ownKeyWindow = { Self.hub(.desktops) }
        core.ownKeyWindowDidChange()
        let ids = made.last?.rows.map(\.id) ?? []
        #expect(ids.contains(KeyboardTap.kiwiHubFollowID))
        #expect(ids.count == 2)
    }
}

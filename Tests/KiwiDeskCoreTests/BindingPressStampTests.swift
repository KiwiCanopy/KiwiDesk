import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A registrar that keeps what is registered and fires a bare row
/// as Carbon does while Hyper is held; Hyper wants releases.
@MainActor
private final class LiveRegistrar: HotkeyRegistrar,
    HotkeyReleaseReporting
{
    var onRelease: @MainActor (UInt32) -> Void = { _ in }
    var live: [UInt32: (code: UInt32, mask: UInt32, fire: () -> Void)] =
        [:]
    private var nextID: UInt32 = 1

    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        defer { nextID += 1 }
        live[nextID] = (keyCode, modifiers.carbonMask, handler)
        return nextID
    }

    func unregister(id: UInt32) { live[id] = nil }

    func press(_ code: UInt32) {
        live.values.first { $0.code == code && $0.mask == 0 }?.fire()
    }
}

/// A fired binding stamps the press (#3919): Hyper is no event
/// flag and a sequence's end key is often a bare letter, so the
/// tap's filter misses both, and the binding notes it itself,
/// before it runs. A Lua timer or an IPC command runs through
/// `execute` and stamps nothing.
@Suite("A fired binding stamps its press (#3919)")
@MainActor
struct BindingPressStampTests {
    private func manager() -> KeybindingManager {
        let keys = KeybindingManager(registrar: NoopHotkeyRegistrar())
        keys.onLog = { _ in }
        keys.pressClock = { 40 }
        return keys
    }

    @Test("The press is stamped before the binding runs")
    func stampPrecedesRun() {
        let keys = manager()
        var inside: KeyPressStamp.Reading?
        keys.firePress(id: nil, label: "test") {
            inside = keys.keyPressStamp.reading(now: 40.25)
        }
        #expect(inside == KeyPressStamp.Reading(at: 40, age: 0.25))
    }

    @Test("An older note never moves the stamp back")
    func stampNeverRegresses() {
        let stamp = KeyPressStamp()
        stamp.note(5)
        stamp.note(3)
        #expect(stamp.reading(now: 6)?.at == 5)
    }

    @Test("A sequence's end key stamps")
    func sequenceEndStamps() {
        let keys = manager()
        keys.sequenceFire(ref: 1)
        #expect(keys.keyPressStamp.reading(now: 40)?.at == 40)
    }

    @Test("A Hyper row, registered bare while Hyper is held, stamps")
    func hyperRowStamps() throws {
        let registrar = LiveRegistrar()
        let keys = KeybindingManager(registrar: registrar)
        keys.onLog = { _ in }
        keys.pressClock = { 40 }
        let hyperH = try #require(KeyCombo.parse("hyper+h"))
        let layer = KeybindingManager.defaultLayer
        keys.replaceLayers(
            [layer: [hyperH: 1]],
            icons: [:],
            preferredLayer: layer,
            kiwiHubSideRefs: []
        )
        keys.hyperEnabled = true
        registrar.press(HyperSourceKey.triggerKeyCode)
        #expect(keys.keyPressStamp.reading(now: 40) == nil)
        registrar.press(hyperH.keyCode)
        #expect(keys.keyPressStamp.reading(now: 40)?.at == 40)
    }

    @Test("A sided chord the keyboard tap answers stamps")
    func tapRowStamps() throws {
        let keys = manager()
        var made: FakeKeyboardTap?
        keys.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            made = tap
            return tap
        }
        keys.bind(try #require(KeyCombo.parse("rcmd+h")), ref: 1)
        keys.modifierSides = true
        let row = try #require(made?.rows.first)
        keys.tapFire(row.id)
        #expect(keys.keyPressStamp.reading(now: 40)?.at == 40)
    }

    @Test("A command run through execute stamps nothing")
    func executeDoesNotStamp() {
        let core = makeTestCore(
            configDirectory: testTemporaryDirectory.appendingPathComponent(
                "kiwidesk-binding-stamp-\(UUID().uuidString)"
            )
        )
        core.keys.pressClock = { 40 }
        _ = core.execute("focus", args: [.string("right")])
        _ = core.execute("get_state", args: [])
        #expect(core.keys.keyPressStamp.reading(now: 40) == nil)
    }
}

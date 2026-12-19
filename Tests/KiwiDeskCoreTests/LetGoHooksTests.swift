import Foundation
import Testing

@testable import KiwiDeskCore

/// A registrar that fires a key and reports its release.
@MainActor
private final class LiveRegistrar: HotkeyRegistrar,
    HotkeyReleaseReporting
{
    var onRelease: @MainActor (UInt32) -> Void = { _ in }
    var live: [UInt32: (code: UInt32, fire: () -> Void)] = [:]
    private var nextID: UInt32 = 1

    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        defer { nextID += 1 }
        live[nextID] = (keyCode, handler)
        return nextID
    }

    func unregister(id: UInt32) { live[id] = nil }

    func press(_ code: UInt32) {
        live.values.first { $0.code == code }?.fire()
    }

    func release(_ code: UInt32) {
        live.first { $0.value.code == code }.map { onRelease($0.key) }
    }
}

/// What KiwiHub reads to know which keys opened it and when Hyper is
/// let go (#3964): the chord whose callback runs, and the Hyper
/// key's own release, no other end of its hold.
@Suite("The keys behind a press (#3964)")
@MainActor
struct LetGoHooksTests {
    private let layer = KeybindingManager.defaultLayer

    @Test("a callback reads the chord that ran it, and none after")
    func firingCombo() throws {
        let registrar = LiveRegistrar()
        let keys = KeybindingManager(registrar: registrar)
        keys.onLog = { _ in }
        let lua = try #require(LuaInterpreter())
        keys.lua = lua
        var heard: [KeyCombo?] = []
        lua.register("probe") { _ in
            heard.append(keys.firingCombo)
            return .value(.none)
        }
        let ref = try lua.makeFunction(body: "KiwiDesk.probe()").get()
        let end = try lua.makeFunction(body: "KiwiDesk.probe()").get()
        let combo = try #require(KeyCombo.parse("ctrl+option+y"))
        keys.bind(combo, ref: ref)
        registrar.press(combo.keyCode)
        #expect(heard == [combo])
        #expect(keys.firingCombo == nil)
        // A sequence's end key leaves nothing to let go of.
        keys.sequenceFire(ref: end)
        #expect(heard == [combo, nil])
        // Nor does one fired while a chord's own callback runs.
        keys.simulatingFire(of: combo) { keys.sequenceFire(ref: end) }
        #expect(heard == [combo, nil, nil])
    }

    @Test("only the Hyper key's own release says it was let go")
    func hyperLetGo() throws {
        let registrar = LiveRegistrar()
        let keys = KeybindingManager(registrar: registrar)
        keys.onLog = { _ in }
        var watchdog: (@MainActor () -> Void)?
        keys.hyperSchedule = { _, work in
            watchdog = work
            return {}
        }
        let hyperH = try #require(KeyCombo.parse("hyper+h"))
        keys.replaceLayers(
            [layer: [hyperH: 1]],
            icons: [:],
            preferredLayer: layer,
            kiwiHubSideRefs: []
        )
        keys.hyperEnabled = true
        var heard: [HyperPhase] = []
        keys.onHyper = { heard.append($0) }
        let f18 = HyperSourceKey.triggerKeyCode
        registrar.press(f18)
        registrar.release(hyperH.keyCode)
        let expire = try #require(watchdog)
        expire()
        // The limit ends the hold with the key still down.
        #expect(heard == [.held, .ended])
        registrar.release(f18)
        #expect(heard == [.held, .ended, .letGo])
        heard = []
        registrar.press(f18)
        registrar.release(f18)
        #expect(heard == [.held, .ended, .letGo])
    }
}

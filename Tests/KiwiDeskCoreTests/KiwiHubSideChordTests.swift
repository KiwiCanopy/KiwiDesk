import Foundation
import Testing

@testable import KiwiDeskCore

/// Keeps what is registered, by key and modifiers.
@MainActor
private final class ChordRegistrar: HotkeyRegistrar {
    var live: [UInt32: KeyCombo] = [:]
    private var nextID: UInt32 = 1

    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        defer { nextID += 1 }
        live[nextID] = KeyCombo(keyCode: keyCode, modifiers: modifiers)
        return nextID
    }

    func unregister(id: UInt32) { live[id] = nil }
}

/// A side that is off gives its chord back to macOS and other apps
/// and takes it again when it is on (owner, 2026-12-25, #4166).
@Suite("An off KiwiHub side gives its chord back (#4166)")
@MainActor
struct KiwiHubSideChordTests {
    private let view = "ctrl+alt+l"
    private let lastApp = "ctrl+alt+u"
    private let other = "ctrl+alt+p"
    private let viewDoor: KiwiHubDoor
    private let lastAppDoor: KiwiHubDoor

    init() throws {
        viewDoor = try #require(KiwiHubDoor(lua: KiwiHubSide.view.lua))
        lastAppDoor = try #require(KiwiHubDoor(lua: KiwiHubSide.lastAppLua))
    }

    @Test("an opener is marked with its side, and whether it is the side's")
    func doors() {
        #expect(viewDoor.side == .view && viewDoor.opensSide)
        #expect(lastAppDoor.side == .windows && !lastAppDoor.opensSide)
        #expect(KiwiHubDoor(lua: "kiwivision.toggle()") == nil)
    }

    private func combo(_ text: String) throws -> KeyCombo {
        try #require(KeyCombo.parse(text))
    }

    private func layers(_ extra: [KeyBinding] = []) -> [KeyLayer] {
        [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(combo: view, lua: KiwiHubSide.view.lua),
                    KeyBinding(combo: lastApp, lua: KiwiHubSide.lastAppLua),
                    KeyBinding(combo: other, lua: "kiwivision.toggle()"),
                ] + extra
            )
        ]
    }

    private func turn(_ side: String, _ on: Bool, _ core: KiwiCore) {
        #expect(
            core.execute(
                "kiwihub.set_side",
                args: [.string(side), .bool(on)]
            ).isSuccess
        )
    }

    @Test("the chord goes with the side and returns with it")
    func roundTrip() throws {
        let registrar = ChordRegistrar()
        let keys = KeybindingManager(registrar: registrar)
        keys.onLog = { _ in }
        let (l, u, p) = try (combo(view), combo(lastApp), combo(other))
        keys.replaceLayers(
            ["default": [l: 1, u: 2, p: 3]],
            icons: [:],
            preferredLayer: "default",
            kiwiHubDoors: [1: viewDoor, 2: lastAppDoor]
        )
        let all = Set([l, u, p])
        #expect(Set(registrar.live.values) == all)
        keys.setKiwiHubSides(on: [.windows, .shortcuts, .desktops])
        #expect(Set(registrar.live.values) == [u, p])
        #expect(keys.layerChords == [u, p])
        #expect(keys.activationFailures.isEmpty)
        // The layer still declares it.
        #expect(Set(keys.bindings(for: "default").keys) == all)
        keys.setKiwiHubSides(on: [.view])
        #expect(Set(registrar.live.values) == [l, p])
        keys.setKiwiHubSides(on: KiwiHubSide.allCases)
        #expect(Set(registrar.live.values) == all)
    }

    @Test("a load marks every opener, the last-app one as Windows'")
    func loadMarks() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-hubchord-\(UUID().uuidString)")
        )
        let lua = try #require(LuaInterpreter())
        core.keys.lua = lua
        turn("windows", false, core)
        core.applyStructuredKeybindings(
            layers: layers(),
            profile: nil,
            lua: lua
        )
        let (l, u, p) = try (combo(view), combo(lastApp), combo(other))
        #expect(core.keys.layerChords == [l, p])
        turn("windows", true, core)
        #expect(core.keys.layerChords == [l, u, p])
        turn("view", false, core)
        #expect(core.keys.layerChords == [u, p])
        #expect(core.opensOffKiwiHubSide(KiwiHubSide.view.lua))
        #expect(!core.opensOffKiwiHubSide(KiwiHubSide.lastAppLua))
        #expect(!core.opensOffKiwiHubSide("kiwivision.toggle()"))
        // The stored rows, which reserve the chord, keep all three.
        let stored = core.liveKeybindingSnapshot()?.keyLayers.first
        #expect(stored?.bindings.count == 3)
    }

    @Test("an off side's Hyper chord leaves Hyper without a shortcut")
    func hyper() throws {
        let keys = KeybindingManager(registrar: ChordRegistrar())
        keys.replaceLayers(
            ["default": [try combo("hyper+l"): 1]],
            icons: [:],
            preferredLayer: "default",
            kiwiHubDoors: [1: viewDoor]
        )
        #expect(keys.hyperHasShortcuts)
        keys.setKiwiHubSides(on: [.windows])
        #expect(!keys.hyperHasShortcuts)
    }

    @Test("a released or reset binding drops its mark")
    func marksGo() throws {
        let keys = KeybindingManager(registrar: ChordRegistrar())
        keys.kiwiHubDoors.refs = [1: viewDoor, 2: lastAppDoor]
        keys.releaseBinding(1)
        #expect(keys.kiwiHubDoors.refs == [2: lastAppDoor])
        keys.reset()
        #expect(keys.kiwiHubDoors.refs.isEmpty)
    }
}

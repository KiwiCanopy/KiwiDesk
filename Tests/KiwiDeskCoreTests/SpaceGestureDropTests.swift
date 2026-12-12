import Foundation
import Testing

@testable import KiwiDeskCore

/// A gone Space's trackpad gestures go with its shortcuts (#3870,
/// amending #1827): a gesture naming it would fire into the next
/// Space minted under its number. A dropped gesture goes dead; it
/// never hands its key to a seed or to the base under a profile.
@Suite("A gone Space's gestures (#3870)", .serialized)
@MainActor
struct SpaceGestureDropTests {
    private let desk = HeldSpaceDesk()
    /// Seeded on the default layer (`focus_space_last`).
    private let tap = GestureKey(.tap3)
    private let swipe = GestureKey(.swipe3, [.control, .option])
    private let other = GestureKey(.tap4)
    /// Seeded nowhere.
    private let bare = GestureKey(.tap3, [.control, .option, .shift])
    private let loose = GestureKey(.tap4, [.control, .option, .shift])

    private func run(_ verb: String, _ space: String) -> GestureEntry {
        .bound(.run(action(verb, space)))
    }

    private func action(_ verb: String, _ space: String) -> LuaAction {
        LuaAction(lua: "KiwiDesk.\(verb)(\(space))", kind: .navigation)
    }

    /// Bindings on Space 9 (quoted and bare), plus some on Space 1.
    private var named: GestureMap {
        GestureMap([
            tap: run("focus_space", "\"9\""),
            swipe: .bound(
                .split([
                    .up: action("move_to_space", "9"),
                    .down: action("focus_space", "\"1\""),
                ])
            ),
            other: run("focus_space", "\"1\""),
        ])
    }

    /// What `named` keeps once Space 9 is gone, where nothing lies
    /// beneath `tap`.
    private var kept: GestureMap {
        GestureMap([
            swipe: .bound(.split([.down: action("focus_space", "\"1\"")])),
            other: run("focus_space", "\"1\""),
        ])
    }

    /// Space 9 made by a move, then emptied and left: it drops.
    private func dropScratch(_ core: KiwiCore) {
        let scratch = SpaceID(9)
        core.execute(
            "move_to_space",
            args: [.string(scratch.raw), .number(13)]
        )
        core.execute(
            "pin_space_to_display",
            args: [.string(scratch.raw), .string(desk.builtIn.fingerprint)]
        )
        core.retile()
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.add(WindowID(13), to: SpaceID(1))
        core.retile()
    }

    private func studio(_ gesture: LayerGestures) -> Profile {
        var profile = desk.profile(
            "studio",
            screens: [desk.builtIn.fingerprint],
            spaces: [SpaceID(1)]
        )
        profile.gesture = gesture
        return profile
    }

    @Test("a base gesture alone owes the drop and goes dead live")
    func baseGestureDrops() throws {
        let core = try desk.docked()
        var config = GuiConfig()
        config.gesture = LayerGestures([
            KeyLayer.defaultName: named, "Coding": named,
        ])
        try core.guiConfigStore.save(config)
        core.refreshStructuredOverrides(keys: true)
        #expect(
            core.mouse.gestures.resolved[tap]
                == .run(action("focus_space", "\"9\""))
        )
        dropScratch(core)
        #expect(core.state.workspaces[SpaceID(9)] == nil)
        #expect(core.state.owedShortcutDrops.isEmpty)
        // The seed under `tap` stays shut; no seed lies on Coding.
        var seeded = kept
        seeded[tap] = .unbound
        let base = core.guiConfigStore.load()?.gesture
        #expect(
            base
                == LayerGestures([
                    KeyLayer.defaultName: seeded, "Coding": kept,
                ])
        )
        #expect(core.mouse.gestures.resolved[tap] == nil)
    }

    @Test("a profile gesture alone owes the drop; the base stays shut")
    func profileGestureDrops() throws {
        let core = try desk.docked()
        var config = GuiConfig()
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([bare: run("focus_space", "\"1\"")])
        )
        try core.guiConfigStore.save(config)
        var map = named
        map[bare] = run("focus_space", "\"9\"")
        try core.profiles.write(studio(LayerGestures(defaultLayer: map)))
        dropScratch(core)
        #expect(core.state.workspaces[SpaceID(9)] == nil)
        // The seed answers under `tap`, the base under `bare`.
        var dead = kept
        dead[tap] = .unbound
        dead[bare] = .unbound
        let profile = try core.profiles.read(name: "studio").gesture
        #expect(profile == LayerGestures(defaultLayer: dead))
    }

    @Test("a profile's mark over an emptied base key goes")
    func danglingMarkGoes() throws {
        let core = try desk.docked()
        var config = GuiConfig()
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([bare: run("focus_space", "\"9\"")])
        )
        try core.guiConfigStore.save(config)
        let marks = GestureMap([
            bare: .unbound, tap: .unbound, loose: .unbound,
        ])
        try core.profiles.write(studio(LayerGestures(defaultLayer: marks)))
        dropScratch(core)
        #expect(core.guiConfigStore.load()?.gesture.isEmpty == true)
        // Marks over keys the drop never touched stay.
        let profile = try core.profiles.read(name: "studio").gesture
        let left = GestureMap([tap: .unbound, loose: .unbound])
        #expect(profile == LayerGestures(defaultLayer: left))
    }

    @Test("a split losing its last arm goes; one never armed stays")
    func emptiedSplits() {
        let gone: Set<SpaceID> = [SpaceID(9)]
        let empty = GestureEntry.bound(
            .split(GestureSplit(axes: [:], arms: [:]))
        )
        let lone = GestureMap([
            swipe: .bound(.split([.up: action("focus_space", "9")])),
            bare: empty,
        ])
        let trimmed = LayerGestures(["Coding": lone])
            .removingRuns(naming: gone) { _, _ in false }
        let left = LayerGestures(["Coding": GestureMap([bare: empty])])
        #expect(trimmed == left)
        #expect(LayerGestures(["Coding": lone]).names(gone))
        #expect(!trimmed.names(gone))
    }
}

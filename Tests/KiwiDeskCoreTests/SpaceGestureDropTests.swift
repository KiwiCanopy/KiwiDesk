import Foundation
import Testing

@testable import KiwiDeskCore

/// A gone Space's trackpad gestures go with its shortcuts (#3870,
/// amending #1827): a gesture naming it would fire into the next
/// Space minted under its number.
@Suite("A gone Space's gestures (#3870)", .serialized)
@MainActor
struct SpaceGestureDropTests {
    private let desk = HeldSpaceDesk()
    private let tap = GestureKey(.tap3)
    private let swipe = GestureKey(.swipe3, [.control, .option])
    private let other = GestureKey(.tap4)

    private func action(_ verb: String, _ space: String) -> LuaAction {
        LuaAction(lua: "KiwiDesk.\(verb)(\(space))", kind: .navigation)
    }

    /// Bindings on Space 9 (quoted and bare), plus one on Space 1.
    private var named: GestureMap {
        GestureMap([
            tap: .bound(.run(action("focus_space", "\"9\""))),
            swipe: .bound(
                .split([
                    .up: action("move_to_space", "9"),
                    .down: action("focus_space", "\"1\""),
                ])
            ),
            other: .bound(.run(action("focus_space", "\"1\""))),
        ])
    }

    /// What `named` keeps once Space 9 is gone.
    private var kept: GestureMap {
        GestureMap([
            swipe: .bound(.split([.down: action("focus_space", "\"1\"")])),
            other: .bound(.run(action("focus_space", "\"1\""))),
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

    @Test("a gesture alone owes the drop, in the base and a profile")
    func gestureOnlyDrops() throws {
        let core = try desk.docked()
        var config = GuiConfig()
        config.gesture = LayerGestures(["Coding": named])
        try core.guiConfigStore.save(config)
        var studio = desk.profile(
            "studio",
            screens: [desk.builtIn.fingerprint],
            spaces: [SpaceID(1)]
        )
        studio.gesture = LayerGestures(defaultLayer: named)
        try core.profiles.write(studio)
        dropScratch(core)
        #expect(core.state.workspaces[SpaceID(9)] == nil)
        #expect(core.state.owedShortcutDrops.isEmpty)
        let base = core.guiConfigStore.load()?.gesture
        #expect(base == LayerGestures(["Coding": kept]))
        let profile = try core.profiles.read(name: "studio").gesture
        #expect(profile == LayerGestures(defaultLayer: kept))
    }

    @Test("a map left empty stores nothing")
    func emptiedMapGoes() {
        let gestures = LayerGestures(
            defaultLayer: GestureMap([
                tap: .bound(.run(action("focus_space", "9"))),
                swipe: .bound(.split([.up: action("focus_space", "9")])),
            ])
        )
        let trimmed = gestures.removingRuns(naming: [SpaceID(9)])
        #expect(trimmed.isEmpty)
        #expect(gestures.names([SpaceID(9)]))
        #expect(!trimmed.names([SpaceID(9)]))
    }
}

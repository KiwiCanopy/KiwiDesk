import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The "Shortcuts use" switch over the gesture rows (#3444): the
/// seeds follow the base, a stored row and a profile's override
/// move with the shared map, the moved rows read as the switch's
/// one row, and a row the switch could not move is listed.
@Suite("Shortcut base switch over gestures (#3444)", .serialized)
@MainActor
struct ShortcutBaseGestureTests {
    private let pan: ScrollChord = [.control, .option]
    private let hyper: ScrollChord = [.hyper]

    /// Work is loaded and edited; Home follows the shared map with
    /// `home` as its own override.
    private func model(
        base: GestureMap = GestureMap(),
        home: GestureMap? = nil
    ) throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.gesture = LayerGestures(defaultLayer: base)
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work", nil))
        try core.profiles.write(profile("Home", home))
        let model = makeTestModel(core: core)
        model.reload()
        return (model, core)
    }

    private func profile(_ name: String, _ gesture: GestureMap?) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings(),
            gesture: gesture.map { LayerGestures(defaultLayer: $0) }
        )
    }

    @Test("the seeds follow the switch and the pill reads one row")
    func seedsFollow() throws {
        LocalizationManager.shared.select("en")
        let (model, _) = try model()
        model.setShortcutBase(.hyper)
        #expect(model.config.gesture.isEmpty)
        let page = GestureListEdits.rows(
            in: model.config.gesture[KeyLayer.defaultName],
            on: .mouse,
            scope: .defaultLayer(on: model.config.shortcutBase)
        )
        #expect(page.contains(GestureKey(.drag, hyper)))
        #expect(!page.contains(GestureKey(.drag, pan)))
        let rows = SettingsDiffRowSource.rows(for: model)
        #expect(!rows.contains { $0.key == .shortcuts(.gestureBindings) })
        #expect(model.gestureRowsLeftOnStandard.isEmpty)
    }

    @Test("a stored row the switch moved reads as the switch's row")
    func movedRowIsTheSwitchs() throws {
        LocalizationManager.shared.select("en")
        let mine = GestureKey(.wheel, pan.union(.shift))
        var base = GestureMap()
        base[mine] = .bound(.family(.space))
        let (model, _) = try model(base: base)
        model.setShortcutBase(.hyper)
        // Vacuity: the switch moved the stored row.
        #expect(
            model.config.gesture[KeyLayer.defaultName][
                GestureKey(.wheel, hyper.union(.shift))
            ]
                == .bound(.family(.space))
        )
        let rows = SettingsDiffRowSource.rows(for: model)
        #expect(!rows.contains { $0.key == .shortcuts(.gestureBindings) })
        #expect(
            rows.filter { $0.key == .shortcuts(.shortcutBase) }.count == 1
        )
    }

    @Test("a profile's tombstone moves with the shared map on Save")
    func profileFollowsOnSave() throws {
        var home = GestureMap()
        home[GestureKey(.drag, pan)] = .unbound
        let (model, core) = try model(home: home)
        model.setShortcutBase(.hyper)
        let reach = try #require(model.encodedReach)
        #expect(
            reach.gestures.resolved(for: "Home")[
                GestureKey(.drag, hyper).spelling
            ] == nil
        )
        model.updateActiveProfile()
        #expect(core.guiConfigStore.load()?.shortcutBase == .hyper)
        let stored = try core.profiles.read(name: "Home")
        #expect(
            stored.gesture?[KeyLayer.defaultName][GestureKey(.drag, hyper)]
                == .unbound
        )
        #expect(
            stored.gesture?[KeyLayer.defaultName][GestureKey(.drag, pan)]
                == nil
        )
    }

    @Test("a profile's copy of a shared gesture moves with it (#4299)")
    func copyFollowsOnSave() throws {
        let old = GestureKey(.wheel, pan.union(.shift))
        let new = GestureKey(.wheel, hyper.union(.shift))
        var shared = GestureMap()
        shared[old] = .bound(.family(.space))
        let (model, core) = try model(base: shared, home: shared)
        #expect(!model.isDirty)
        model.setShortcutBase(.hyper)
        model.updateActiveProfile()
        let base = try #require(core.guiConfigStore.load()).gesture
        #expect(base[KeyLayer.defaultName][new] == .bound(.family(.space)))
        #expect(base[KeyLayer.defaultName][old] == nil)
        // Home's own still, on the new key alone (#4448).
        let home = try core.profiles.read(name: "Home").gesture
        #expect(home?[KeyLayer.defaultName][new] == .bound(.family(.space)))
        #expect(home?[KeyLayer.defaultName][old] == nil)
    }

    /// Home's own gesture already sits on the new key, so its equal one
    /// has nowhere to go and stays (#4448).
    @Test("a profile's gesture on the new key outlives the switch")
    func copyYieldsToAnOwnGesture() throws {
        let old = GestureKey(.wheel, pan.union(.shift))
        let new = GestureKey(.wheel, hyper.union(.shift))
        let mine = GestureEntry.bound(
            .run(LuaAction(lua: "mine()", kind: .custom))
        )
        var shared = GestureMap()
        shared[old] = .bound(.family(.space))
        var own = shared
        own[new] = mine
        let (model, core) = try model(base: shared, home: own)
        model.setShortcutBase(.hyper)
        model.updateActiveProfile()
        let home = try core.profiles.read(name: "Home").gesture
        #expect(home?[KeyLayer.defaultName][new] == mine)
        #expect(
            home?[KeyLayer.defaultName][old] == .bound(.family(.space))
        )
    }

    @Test("a seed whose ✦ key a row holds stays and is listed")
    func heldSeedIsListed() throws {
        var base = GestureMap()
        base[GestureKey(.drag, hyper)] = .bound(.grab(.resize))
        let (model, _) = try model(base: base)
        model.setShortcutBase(.hyper)
        #expect(
            model.config.gesture[KeyLayer.defaultName][GestureKey(.drag, pan)]
                == .bound(.grab(.move))
        )
        let left = model.gestureRowsLeftOnStandard
        #expect(
            left.map(\.reason) == [
                .taken(target: GestureKey(.drag, hyper), by: .grab(.resize))
            ]
        )
    }

    @Test("a pinned seed lands in gui.json and every profile on Save")
    func pinnedSeedSaves() throws {
        var base = GestureMap()
        base[GestureKey(.drag, hyper)] = .bound(.grab(.resize))
        let (model, core) = try model(base: base)
        model.setShortcutBase(.hyper)
        model.updateActiveProfile()
        let stored = try #require(core.guiConfigStore.load())
        #expect(stored.shortcutBase == .hyper)
        #expect(
            stored.gesture[KeyLayer.defaultName][GestureKey(.drag, pan)]
                == .bound(.grab(.move))
        )
        let home = try core.profiles.read(name: "Home")
        let resolved = GestureSeeds.resolved(
            base: stored.gesture[KeyLayer.defaultName],
            profile: home.gesture?[KeyLayer.defaultName],
            shortcutBase: .hyper,
            layer: KeyLayer.defaultName
        )
        #expect(resolved[GestureKey(.drag, pan)] == .grab(.move))
        #expect(resolved[GestureKey(.drag, hyper)] == .grab(.resize))
    }

    /// The switch's gesture pass reads the draft's map, so an edit
    /// after the switch re-runs it.
    @Test("a gesture edit after the switch re-runs the layer pass")
    func passFollowsTheDraft() throws {
        let (model, _) = try model()
        model.setShortcutBase(.hyper)
        let before = model.layeredReach?.storedGestureBase
        GestureListEdits.set(
            .grab(.resize),
            at: GestureKey(.drag, pan),
            in: &model.config.gesture[KeyLayer.defaultName],
            scope: .defaultLayer(on: model.config.shortcutBase)
        )
        let after = model.layeredReach?.storedGestureBase
        #expect(before != after)
        #expect(
            after?[KeyLayer.defaultName][GestureKey(.drag, pan)]
                == .bound(.grab(.move))
        )
    }

    @Test("another profile's own ⌃⌥ row is listed")
    func otherProfileRowIsListed() throws {
        var home = GestureMap()
        home[GestureKey(.wheel, pan.union(.shift))] = .bound(.family(.walk))
        let (model, _) = try model(home: home)
        model.setShortcutBase(.hyper)
        #expect(
            model.gestureRowsLeftOnStandard.map(\.reason) == [
                .profile("Home")
            ]
        )
    }

    @Test("↺ on the switch puts the gesture map back whole")
    func revertRestores() throws {
        var base = GestureMap()
        base[GestureKey(.drag, hyper)] = .bound(.grab(.resize))
        let (model, _) = try model(base: base)
        model.setShortcutBase(.hyper)
        #expect(model.config.gesture[KeyLayer.defaultName] != base)
        let row = try #require(
            SettingsDiffRowSource.rows(for: model).first {
                $0.key == .shortcuts(.shortcutBase)
            }
        )
        model.revert(row)
        #expect(model.config.shortcutBase == .standard)
        #expect(model.config.gesture[KeyLayer.defaultName] == base)
    }

    /// Another gesture edited, so the map does not go back whole.
    @Test(
        "the way back leaves a gesture saved on ✦, and no other",
        arguments: [true, false]
    )
    func savedOnHyperStays(byRevert: Bool) throws {
        let mine = GestureKey(.tap5, hyper)
        var base = GestureMap()
        base[mine] = .bound(.family(.space))
        base[GestureKey(.wheel, pan.union(.shift))] = .bound(.family(.walk))
        let (model, _) = try model(base: base)
        model.setShortcutBase(.hyper)
        let layer = KeyLayer.defaultName
        model.config.gesture[layer][GestureKey(.tap3)] = .unbound
        if byRevert {
            model.takeTheirs(.shortcuts(.shortcutBase))
        } else {
            model.setShortcutBase(.standard)
        }
        base[GestureKey(.tap3)] = .unbound
        #expect(model.config.gesture[layer] == base)
    }

    /// The trash took the saved one, so what the switch put on its key
    /// goes back.
    @Test("a gesture moved onto a trashed one's key goes back")
    func movedOntoTrashedGoesBack() throws {
        let mine = GestureKey(.tap5, hyper)
        let moved = GestureKey(.tap5, pan)
        var base = GestureMap()
        base[mine] = .bound(.family(.space))
        base[moved] = .bound(.family(.walk))
        let (model, _) = try model(base: base)
        let layer = KeyLayer.defaultName
        model.config.gesture[layer][mine] = nil
        model.reachEdits.removal[.gesture] = [
            LayerGestureKey(layer, mine).spelling: .everywhere
        ]
        model.setShortcutBase(.hyper)
        try #require(
            model.config.gesture[layer][mine] == .bound(.family(.walk))
        )
        model.setShortcutBase(.standard)
        #expect(model.config.gesture[layer][mine] == nil)
        #expect(model.config.gesture[layer][moved] == .bound(.family(.walk)))
    }
}

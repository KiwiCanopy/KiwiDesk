import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A gesture row's "Applies to" over the draft (#3225): the loaded
/// page shows its profile's own bindings while gui.json keeps the
/// base, a tick writes another profile's file, and a re-keyed row
/// takes its reach along.
@Suite("Gesture reach in the draft", .serialized)
@MainActor
struct GestureReachModelTests {
    private let own = GestureKey(.rightClick, [.control])
    private let lua = LuaAction(lua: "KiwiDesk.reload_config()", kind: .custom)

    /// Work (loaded) binds its own right click; Home is stored and
    /// follows the base.
    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        try core.guiConfigStore.save(config)
        var work = profile("Work")
        work.gesture = LayerGestures(
            defaultLayer: GestureMap([own: .bound(.run(lua))])
        )
        try core.profiles.save(work)
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    @Test("the loaded page shows its own row; gui.json keeps the base")
    func loadedPageIsOwn() throws {
        let model = try makeModel()
        #expect(
            model.config.gesture[KeyLayer.defaultName][own]
                == .bound(.run(lua))
        )
        let row = try #require(model.gestureReach(own.spelling))
        #expect(!row.shared && row.users == ["Work"])
        #expect(model.sidecarConfig.gesture[KeyLayer.defaultName][own] == nil)
    }

    @Test("ticking Home writes Work's row into Home's file")
    func tickHome() throws {
        let model = try makeModel()
        model.setProfile(.gesture, own.spelling, "Home", true)
        model.updateActiveProfile()
        #expect(
            try model.core.profiles.read(name: "Home").gesture?[
                KeyLayer.defaultName
            ][own]
                == .bound(.run(lua))
        )
        #expect(
            model.core.guiConfigStore.load()?.gesture[KeyLayer.defaultName][
                own
            ] == nil
        )
    }

    @Test("a re-keyed row keeps its reach in every profile it held")
    func rekeyCarriesTheReach() throws {
        let model = try makeModel()
        model.setProfile(.gesture, own.spelling, "Home", true)
        model.updateActiveProfile()

        let moved = GestureKey(.rightClick, [.option])
        #expect(model.rekeyGesture(own, to: moved))
        model.updateActiveProfile()

        for name in ["Work", "Home"] {
            let map = try model.core.profiles.read(name: name)
                .gesture?[KeyLayer.defaultName]
            #expect(map?[moved] == .bound(.run(lua)), "\(name)")
            #expect(map?[own] == nil, "\(name)")
        }
        #expect(
            model.core.guiConfigStore.load()?.gesture[KeyLayer.defaultName][
                moved
            ] == nil
        )
    }

    @Test("a listed re-key reads as one move row, its reach folded")
    func rekeyIsOneRow() throws {
        LocalizationManager.shared.select("en")
        let model = try makeModel()
        model.setProfile(.gesture, own.spelling, "Home", true)
        model.updateActiveProfile()

        let moved = GestureKey(.rightClick, [.option])
        #expect(model.rekeyGesture(own, to: moved))

        let rows = SettingsDiffRowSource.rows(for: model).filter {
            $0.key == .shortcuts(.gestureBindings)
        }
        #expect(rows.count == 1)
        #expect(rows.first?.reach != nil)
    }

    @Test("a re-key moves the pick and strands no old key")
    func rekeyMovesThePick() throws {
        let model = try makeModel()
        model.setProfile(.gesture, own.spelling, "Home", true)
        let picked = try #require(model.gestureReach(own.spelling)?.users)
        let moved = GestureKey(.rightClick, [.option])
        #expect(model.rekeyGesture(own, to: moved))
        let map = model.config.gesture[KeyLayer.defaultName]
        #expect(map[moved] == .bound(.run(lua)) && map[own] == nil)
        #expect(model.gestureReach(moved.spelling)?.users == picked)
        #expect(model.reachEdits.reach[.gesture]?[own.spelling] == nil)
        #expect(model.reachEdits.removal[.gesture]?[own.spelling] == nil)
    }

    @Test("a re-key onto a bound gesture changes nothing")
    func rekeyOntoABoundKey() throws {
        let model = try makeModel()
        let held = GestureKey(.wheelClick, own.chord)
        model.config.gesture[KeyLayer.defaultName][held] = .bound(.run(lua))
        model.setProfile(.gesture, own.spelling, "Home", true)
        let before = model.config.gesture
        let edits = model.reachEdits
        #expect(!model.rekeyGesture(own, to: held))
        #expect(
            model.rekeyGestureInput(own, to: .wheelClick, shared: false)
                == .refused
        )
        #expect(model.config.gesture == before)
        #expect(model.reachEdits == edits)
    }

    @Test("a pending row re-keys without touching the draft")
    func pendingRekey() throws {
        let model = try makeModel()
        let before = model.config.gesture
        let edits = model.reachEdits
        let pending = GestureKey(.rightClick, [.shift])
        let target = GestureKey(.rightClick, [.option])
        #expect(model.rekeyGesture(pending, to: target))
        #expect(
            model.rekeyGestureInput(pending, to: .rotate, shared: false)
                == .unbound
        )
        #expect(model.config.gesture == before)
        #expect(model.reachEdits == edits)
    }

    /// `.run` fits a click and no rotation.
    @Test("a new gesture keeps the action only where it takes it")
    func newGestureKeepsWhatFits() throws {
        let model = try makeModel()
        let click = GestureKey(.wheelClick, own.chord)
        #expect(
            model.rekeyGestureInput(own, to: .wheelClick, shared: false)
                == .moved
        )
        var map = model.config.gesture[KeyLayer.defaultName]
        #expect(map[click] == .bound(.run(lua)) && map[own] == nil)
        #expect(model.reachEdits.removal[.gesture]?[own.spelling] == nil)

        #expect(
            model.rekeyGestureInput(click, to: .rotate, shared: false)
                == .unbound
        )
        map = model.config.gesture[KeyLayer.defaultName]
        #expect(map[click] == nil)
        #expect(map[GestureKey(.rotate, own.chord)] == nil)
        // The stored row is the one that goes (#4419).
        #expect(model.reachEdits.removal[.gesture]?[own.spelling] == .here)
        #expect(model.reachEdits.origins.isEmpty)
    }

    @Test("a shared row that drops its action leaves the others theirs")
    func sharedDropStaysHere() throws {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.gesture[KeyLayer.defaultName][own] = .bound(.run(lua))
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work"))
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()

        #expect(
            model.rekeyGestureInput(own, to: .rotate, shared: true)
                == .unbound
        )
        model.updateActiveProfile()

        #expect(
            core.guiConfigStore.load()?.gesture[KeyLayer.defaultName][own]
                == .bound(.run(lua))
        )
        #expect(
            try core.profiles.read(name: "Work").gesture?[
                KeyLayer.defaultName
            ][own] == .unbound
        )
        #expect(
            try core.profiles.read(name: "Home").gesture?[
                KeyLayer.defaultName
            ][own] == nil
        )
    }

    /// The wiring the model tests above cannot reach: the row's calls
    /// and the card's re-sort on a page change.
    @Test("the row's re-key and the card's re-sort are wired")
    func rekeyAndResortWiring() throws {
        for (function, call) in [
            ("rekey", "model.rekeyGesture(key, to: target)"),
            (
                "rekeyInput",
                "model.rekeyGestureInput( key, to: input, "
                    + "shared: sharedReach != nil )"
            ),
        ] {
            let body = try SourceScan.functionBody(
                of: function,
                in: "GestureListRow.swift",
                under: "Settings/Components/Gestures",
                root: "Sources/KiwiDesk"
            ).split(whereSeparator: \.isWhitespace).joined(separator: " ")
            #expect(body.contains(call), Comment(rawValue: function))
        }
        let card = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings")
                .appendingPathComponent("Components/Gestures")
                .appendingPathComponent("GestureListCard.swift")
        )
        #expect(card.contains(".onChange(of: model.reachPage) { reload() }"))
    }
}

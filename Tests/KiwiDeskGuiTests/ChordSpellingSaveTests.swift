import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A chord recorded in another spelling than the files have lands on
/// the files' one, so a stored page's file and the key table agree
/// (#4396).
@Suite("One chord in two spellings saves as one (#4396)", .serialized)
@MainActor
struct ChordSpellingSaveTests {
    private static let old = KeyBinding(combo: "option+t", lua: "old()")
    private static let mine = KeyBinding(combo: "alt+t", lua: "mine()")

    /// Work is loaded; Home, stored, follows the shared ⌥T.
    private func makeModel(_ shared: KeyBinding = old) throws -> SettingsModel
    {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: [shared])
        ]
        try core.guiConfigStore.save(config)
        for name in ["Work", "Home"] {
            let profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1")],
                spaceModes: [:],
                settings: TilingSettings()
            )
            if name == "Work" {
                try core.profiles.save(profile)
            } else {
                try core.profiles.write(profile)
            }
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func runs(_ model: SettingsModel, _ name: String) throws
        -> [String]
    {
        let base = model.core.guiConfigStore.load()?.layers ?? []
        let stored = try model.core.profiles.read(name: name).layers
        return (stored?.resolved(onto: base) ?? base)
            .flatMap(\.bindings).map { "\($0.combo) \($0.lua)" }
    }

    @Test("a stored page's own row takes the shared one's spelling")
    func storedPage() throws {
        let model = try makeModel()
        model.selectEditTarget("Home")
        model.config.layers[0].bindings = [Self.mine]
        model.saveEditedProfile()
        #expect(try runs(model, "Home") == ["option+t mine()"])
        #expect(try runs(model, "Work") == ["option+t old()"])
        let file = try model.core.profiles.read(name: "Home").layers
        #expect(file?.removed.isEmpty == true)
    }

    /// The recorder can spell the chord a row has another way.
    private func recordAgain(_ model: SettingsModel) {
        model.config.layers[0].bindings[0].combo = "alt+t"
    }

    @Test("the same chord recorded again still counts everyone")
    func recordedAgain() throws {
        let model = try makeModel()
        recordAgain(model)
        let row = model.config.layers[0].bindings[0]
        #expect(model.keyReach(row.id)?.users == ["Work", "Home"])
        #expect(model.keyRemovalReach(row) != nil)
        model.updateActiveProfile()
        for name in ["Work", "Home"] {
            #expect(try runs(model, name) == ["option+t old()"], "\(name)")
        }
    }

    /// A key sequence goes by its leader's text.
    @Test("a leader recorded again still counts everyone")
    func leaderRecordedAgain() throws {
        let tree = KeyBinding.sequence(
            combo: "option+t",
            label: "Leader",
            steps: [KeyBinding(combo: "h", lua: "old()")]
        )
        let model = try makeModel(tree)
        recordAgain(model)
        let row = model.config.layers[0].bindings[0]
        let reading = try #require(model.keyReach(row.id))
        #expect(reading.users == ["Work", "Home"])
        #expect(reading.clashing.isEmpty)
        #expect(model.keyRemovalReach(row) != nil)
    }

    @Test("a copy of a stored page still follows the shared row")
    func copiedPage() throws {
        let model = try makeModel()
        model.selectEditTarget("Home")
        recordAgain(model)
        model.saveEditedProfileCopy(named: "Copy")
        #expect(model.profileWarning == nil)
        let file = try model.core.profiles.read(name: "Copy").layers
        #expect(file?.isEmpty ?? true)
        #expect(try runs(model, "Copy") == ["option+t old()"])
    }
}

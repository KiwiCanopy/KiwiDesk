import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The trash of an app rule or a gesture takes it from the profiles
/// its label names (#4418), as a shortcut's does (#4393).
@Suite("a rule's trash keeps to the ticked profiles (#4418)", .serialized)
@MainActor
struct RuleTrashReachTests {
    private static let app = "com.example.notes"
    private static let titled = SpaceRuleRow(app: app, fragment: "Work")
    private static let bare = SpaceRuleRow(app: app, fragment: nil)

    private func profile(_ name: String, owns: Bool) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        if owns {
            profile.appRules = AppRuleOverride(rules: [Self.app: "1"])
        }
        return profile
    }

    /// Work loaded, Home and Travel stored; the rules are shared, or
    /// each profile has the Space rule as its own; `owners` have it so
    /// beside the equal shared one.
    private func makeModel(
        owned: Bool = false,
        owners: Set<String> = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        if !owned {
            config.appRules = [Self.app: "1"]
            config.titledAppRules = [Self.titled.key: "2"]
            config.floatRules = [Self.app]
            config.tileRules = [Self.app]
        }
        try core.guiConfigStore.save(config)
        try core.profiles.save(
            profile("Work", owns: owned || owners.contains("Work"))
        )
        for name in ["Home", "Travel"] {
            try core.profiles.write(
                profile(name, owns: owned || owners.contains(name))
            )
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    /// Whether `name` has the rule of `family` in the files.
    private func has(
        _ model: SettingsModel,
        _ family: RuleFamily,
        _ name: String
    ) throws -> Bool {
        let reach = try #require(model.encodedReach)
        let app = Self.app
        return switch family {
        case .space: reach.appRules.resolved(app, for: name) != nil
        case .titledSpace:
            reach.titledAppRules.resolved(Self.titled.key, for: name) != nil
        case .float: reach.floatRules.resolved(app, for: name) != nil
        default: reach.tileRules.resolved(app, for: name) != nil
        }
    }

    /// Unticks All profiles and Travel, then runs the row's trash.
    private func trash(_ model: SettingsModel, _ family: RuleFamily) {
        let key = family == .titledSpace ? Self.titled.key : Self.app
        model.setAllProfiles(family, key, false)
        model.setProfile(family, key, "Travel", false)
        switch family {
        case .space: model.removeSpaceRule(Self.bare, .everywhere)
        case .titledSpace: model.removeSpaceRule(Self.titled, .everywhere)
        case .float:
            model.recordRemoval(.float, key, .everywhere)
            model.config.floatRules = []
        default:
            model.recordRemoval(.tile, key, .everywhere)
            model.config.tileRules = []
        }
    }

    @Test(
        "a shared rule stays in the unticked profile",
        arguments: [RuleFamily.space, .titledSpace, .float, .tile]
    )
    func sharedRule(_ family: RuleFamily) throws {
        let model = try makeModel()
        #expect(try has(model, family, "Home"))
        trash(model, family)
        model.updateActiveProfile()
        model.reload()
        #expect(try !has(model, family, "Work"))
        #expect(try !has(model, family, "Home"))
        #expect(try has(model, family, "Travel"))
    }

    @Test("a rule several profiles own stays in the unticked one")
    func ownedRule() throws {
        let model = try makeModel(owned: true)
        trash(model, .space)
        model.updateActiveProfile()
        model.reload()
        #expect(try !has(model, .space, "Work"))
        #expect(try !has(model, .space, "Home"))
        #expect(try has(model, .space, "Travel"))
    }

    /// Who still has the Space rule once Work's trash is saved.
    private func left(_ model: SettingsModel) throws -> [String] {
        model.removeSpaceRule(Self.bare, .everywhere)
        model.updateActiveProfile()
        model.reload()
        return try ["Work", "Home", "Travel"].filter {
            try has(model, .space, $0)
        }
    }

    /// Work's page, `name` having the Space rule as `space` of its own
    /// beside the shared 1.
    private func makeModel(
        _ name: String,
        owning space: SpaceID
    ) throws -> SettingsModel {
        let model = try makeModel(owners: ["Work"])
        var own = try model.core.profiles.read(name: name)
        own.appRules = AppRuleOverride(rules: [Self.app: space])
        try model.core.profiles.write(own)
        model.reload()
        return model
    }

    private func sharedValue(_ model: SettingsModel) -> SpaceID? {
        model.encodedReach?.appRules.base[Self.app]
    }

    /// The label reads the draft's ticks, the files still have the value
    /// as Work's own (#4448).
    @Test("All profiles ticked on an own value, then the trash")
    func tickedSharedFirst() throws {
        let model = try makeModel(owners: ["Work"])
        model.setAllProfiles(.space, Self.app, true)
        #expect(try left(model) == [])
        #expect(sharedValue(model) == nil)
        // The tick joins an equal own value too.
        let joined = try makeModel(owners: ["Work", "Home"])
        joined.setAllProfiles(.space, Self.app, true)
        #expect(try left(joined) == [])
        #expect(sharedValue(joined) == nil)
    }

    /// The trash names every profile, so the shared rule the others
    /// follow goes with Work's different one (#4590).
    @Test("All profiles ticked on another value than the shared one")
    func tickedSharedOverAnother() throws {
        let model = try makeModel("Work", owning: "2")
        model.setAllProfiles(.space, Self.app, true)
        #expect(try left(model) == [])
        #expect(sharedValue(model) == nil)
    }

    /// The ticks gave Home and Travel Work's value, so the trash names
    /// them, whatever the files have there (#4590).
    @Test("boxes ticked by hand beside another shared value")
    func tickedByHandOverAnother() throws {
        let all = try makeModel("Work", owning: "2")
        for name in ["Home", "Travel"] {
            all.setProfile(.space, Self.app, name, true)
        }
        #expect(try left(all) == [])
        #expect(sharedValue(all) == nil)
        let one = try makeModel("Work", owning: "2")
        one.setProfile(.space, Self.app, "Home", true)
        #expect(try left(one) == ["Travel"])
    }

    /// Home keeps its own equal value, and no later profile gets the
    /// shared rule back.
    @Test("a profile unticked under All profiles keeps its own rule")
    func tickedSharedBesideAnUnticked() throws {
        let model = try makeModel(owners: ["Work", "Home"])
        model.setAllProfiles(.space, Self.app, true)
        model.setProfile(.space, Self.app, "Home", false)
        #expect(try left(model) == ["Home"])
        #expect(sharedValue(model) == nil)
    }

    /// The tick joins no profile whose value the draft's no longer is,
    /// though the files still have them equal.
    @Test("a value edited before All profiles leaves an own rule")
    func tickedSharedAfterAnEdit() throws {
        let model = try makeModel(owners: ["Work", "Home"])
        model.setProfile(.space, Self.app, "Home", false)
        model.config.appRules[Self.app] = "2"
        model.setAllProfiles(.space, Self.app, true)
        #expect(try left(model) == ["Home"])
        #expect(sharedValue(model) == nil)
    }

    /// Home's rule is another one, so the trash is not about it.
    @Test("All profiles ticked beside a different own value")
    func tickedSharedBesideAnother() throws {
        let model = try makeModel("Home", owning: "2")
        model.setAllProfiles(.space, Self.app, true)
        #expect(try left(model) == ["Home"])
        #expect(sharedValue(model) == nil)
    }

    @Test("every box ticked by hand names followers and owners alike")
    func tickedEveryBox() throws {
        let model = try makeModel(owners: ["Home"])
        model.setAllProfiles(.space, Self.app, false)
        for name in ["Home", "Travel"] {
            model.setProfile(.space, Self.app, name, true)
        }
        #expect(try left(model) == [])
    }

    /// A Save as New off the Starter hands its edits to the new profile.
    @Test("a handed-over trash names the new profile")
    func handedOver() {
        var edits = RuleReachEdits()
        edits.removal[.space] = [
            "a": .from(["Starter", "Work"]),
            "b": .shared(joining: ["Starter"]),
        ]
        let handed = edits.handing("Starter", to: "Mine").removal[.space]
        #expect(handed?["a"] == .from(["Mine", "Work"]))
        #expect(handed?["b"] == .shared(joining: ["Mine"]))
    }

    /// Ticked for this profile alone, the trash asks nothing.
    @Test("a rule ticked here alone goes here alone")
    func tickedHereAlone() throws {
        let model = try makeModel()
        model.setAllProfiles(.space, Self.app, false)
        for name in ["Home", "Travel"] {
            model.setProfile(.space, Self.app, name, false)
        }
        model.removeSpaceRule(Self.bare, .everywhere)
        model.updateActiveProfile()
        model.reload()
        #expect(try !has(model, .space, "Work"))
        #expect(try has(model, .space, "Home"))
        #expect(try has(model, .space, "Travel"))
    }

    /// A stored gesture: the first seed's.
    private func seedKey(_ model: SettingsModel) throws -> String {
        let seeds = GestureSeeds.seeds(
            on: model.config.shortcutBase,
            layer: KeyLayer.defaultName
        )
        return model.gestureReachKey(try #require(seeds.keys.min()))
    }

    @Test("a gesture's trash records the ticked profiles")
    func gesture() throws {
        let model = try makeModel()
        let key = try seedKey(model)
        model.reachEdits.reach[.gesture] = [key: .listed(["Work", "Home"])]
        model.recordRemoval(.gesture, key, .everywhere)
        #expect(
            model.reachEdits.removal[.gesture]?[key]
                == .from(["Work", "Home"])
        )
        // One made for this profile stays so.
        model.reachEdits = RuleReachEdits()
        model.recordRemoval(.gesture, key, .here)
        #expect(model.reachEdits.removal[.gesture]?[key] == .here)
    }

    /// A new gesture that can't take the row's action, on a row ticked
    /// for this profile alone, which asks nothing.
    @Test("a dropped gesture goes only where it was ticked")
    func droppedGesture() throws {
        let model = try makeModel()
        let key = try seedKey(model)
        model.reachEdits.reach[.gesture] = [key: .listed(["Work"])]
        model.dropGesturePick(key, shared: false)
        #expect(model.reachEdits.removal[.gesture]?[key] == .here)
        #expect(model.reachEdits.reach[.gesture]?[key] == nil)
    }

    /// "All profiles" in a layer only Work and Home have is those two,
    /// as the trash's label says.
    @Test("a gesture's trash in a layer some profiles have")
    func gestureOfAnUnsharedLayer() throws {
        let model = try makeModel()
        let tap = GestureKey(.tap5)
        for name in ["Work", "Home"] {
            var profile = try model.core.profiles.read(name: name)
            profile.layers = KeyLayerOverride(
                layers: [KeyLayer(name: "Nav")]
            )
            let action = GestureAction.run(LuaAction(lua: "\(name)()"))
            profile.gesture = LayerGestures([
                "Nav": GestureMap([tap: .bound(action)])
            ])
            try model.core.profiles.write(profile)
        }
        model.reload()
        let key = LayerGestureKey("Nav", tap).spelling
        model.setAllProfiles(.gesture, key, true)
        let row = try #require(model.gestureReach(key))
        #expect(row.users == ["Work", "Home"])
        model.recordRemoval(.gesture, key, .everywhere)
        model.config.gesture["Nav"][tap] = nil
        let gestures = try #require(model.encodedReach?.gestures)
        for name in ["Work", "Home"] {
            #expect(gestures.resolved(key, for: name) == nil, "\(name)")
        }
    }
}

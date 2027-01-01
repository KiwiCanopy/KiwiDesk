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

    /// The label reads the draft's ticks, the files still have the value
    /// as Work's own (#4448).
    @Test("All profiles ticked on an own value, then the trash")
    func tickedSharedFirst() throws {
        let model = try makeModel(owners: ["Work"])
        model.setAllProfiles(.space, Self.app, true)
        #expect(try left(model) == [])
        #expect(model.encodedReach?.appRules.base[Self.app] == nil)
        // The tick joins an equal own value too; taken back, Home keeps
        // its own.
        let joined = try makeModel(owners: ["Work", "Home"])
        joined.setAllProfiles(.space, Self.app, true)
        #expect(try left(joined) == [])
        let other = try makeModel(owners: ["Work", "Home"])
        other.setReach(.space, Self.app, .shared(joining: []))
        #expect(try left(other) == ["Home"])
    }

    /// Home's rule is another one, so the trash is not about it, and no
    /// later profile gets the shared rule back.
    @Test("All profiles ticked beside a different own value")
    func tickedSharedBesideAnother() throws {
        let model = try makeModel(owners: ["Work"])
        var home = try model.core.profiles.read(name: "Home")
        home.appRules = AppRuleOverride(rules: [Self.app: "2"])
        try model.core.profiles.write(home)
        model.reload()
        model.setAllProfiles(.space, Self.app, true)
        #expect(try left(model) == ["Home"])
        #expect(model.encodedReach?.appRules.base[Self.app] == nil)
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
}

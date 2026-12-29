import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Space or a lineup renamed on one profile's page keeps its
/// shortcuts, gestures and rules in the profiles that still have the
/// old name (#4441, #4442).
@Suite("a rename leaves the other profiles their names", .serialized)
@MainActor
struct SpaceRenameReachTests {
    static let app = "com.example.notes"
    static let titled = "com.example.notes:Work"
    static let click = GestureKey(.rightClick, [.control])
    static let chord = "ctrl+alt+5"

    static func focus(_ space: String) -> String {
        "KiwiDesk.focus_space(\"\(space)\")"
    }

    static func profile(
        _ name: String,
        _ spaces: [SpaceID],
        lineup: String? = nil
    ) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: spaces,
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.lineups = lineup.flatMap {
            Lineup(name: $0, count: 1, cells: [:]).map { [$0] }
        }
        return profile
    }

    /// Work loaded and Home stored; one shared shortcut, gesture, app
    /// rule and titled rule name `shown`'s Space 5 or lineup.
    func makeModel(
        work: [SpaceID] = ["1", "5"],
        home: [SpaceID] = ["1", "5"],
        homeLineup: String? = nil,
        shown lua: String = focus("5"),
        editing: String? = nil,
        kind: KeyBinding.Kind = .navigation,
        gesture: GestureAction? = nil,
        beside rows: [KeyBinding] = [],
        rules: [String: SpaceID] = [:],
        files: (inout GuiConfig) -> Void = { _ in }
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = work
        config.appRules = rules.merging([Self.app: "5"]) { $1 }
        config.titledAppRules = [Self.titled: "5"]
        config.gesture[KeyLayer.defaultName][Self.click] = .bound(
            gesture ?? .run(LuaAction(lua: lua, kind: .custom))
        )
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: Self.chord,
                        lua: lua,
                        kind: kind,
                        label: LineupLuaArg.target(of: lua)
                            .map(LineupLuaArg.label) ?? ""
                    )
                ] + rows
            )
        ]
        files(&config)
        try core.guiConfigStore.save(config)
        let loaded = Self.profile("Work", work, lineup: "Focus")
        // The live page reads the store, not the file.
        core.lineups.stored = loaded.lineups ?? []
        try core.profiles.save(loaded)
        try core.profiles.write(
            Self.profile("Home", home, lineup: homeLineup)
        )
        let model = makeTestModel(core: core)
        if let editing { model.target = .storedProfile(editing) }
        model.reload()
        return model
    }

    /// What `profile` has for the rule, the titled rule, the shortcut
    /// and the gesture, in the draft or, saved, in the files.
    func held(_ model: SettingsModel, _ profile: String) -> [String?] {
        guard let reach = model.encodedReach else { return [] }
        let key = model.gestureReachKey(Self.click)
        return [
            reach.appRules.resolved(Self.app, for: profile)?.raw,
            reach.titledAppRules.resolved(Self.titled, for: profile)?.raw,
            reach.keyLayers.rows(for: profile).first {
                $0.binding.combo == Self.chord
            }?.binding.lua,
            reach.gestures.resolved(key, for: profile)?.luaBodies.first,
        ]
    }

    func all(_ space: String) -> [String?] {
        [space, space, Self.focus(space), Self.focus(space)]
    }

    @Test("the profile that still has the Space keeps all four, saved")
    func holderKeepsThem() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(held(model, "Work") == all("Five"))
        #expect(held(model, "Home") == all("5"))
        model.updateActiveProfile()
        model.reload()
        #expect(model.config.spaces.contains("Five"))
        #expect(held(model, "Work") == all("Five"))
        #expect(held(model, "Home") == all("5"))
        let shared = try #require(model.core.guiConfigStore.load())
        #expect(shared.appRules == [Self.app: "5"])
        #expect(shared.layers[0].bindings.map(\.lua) == [Self.focus("5")])
    }

    @Test("a stored page's rename leaves the loaded profile its Space")
    func storedPage() throws {
        let model = try makeModel(editing: "Home")
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.saveEditedProfile()
        #expect(held(model, "Home") == all("Five"))
        #expect(held(model, "Work") == all("5"))
    }

    @Test("with no other holder the shared ones follow")
    func noHolder() throws {
        let model = try makeModel(home: ["1"])
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(held(model, "Work") == all("Five"))
        #expect(held(model, "Home") == all("Five"))
        #expect(model.encodedReach?.appRules.base == [Self.app: "Five"])
    }

    @Test("a tick after the rename wins")
    func tickWins() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.setAllProfiles(.space, Self.app, true)
        #expect(
            model.encodedReach?.appRules.resolved(Self.app, for: "Home")
                == "Five"
        )
    }

    @Test("a rule sent to another Space after the rename stays shared")
    func handEditStaysShared() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.appRules[Self.app] = "1"
        for name in ["Work", "Home"] {
            #expect(held(model, name).first == "1", "\(name)")
        }
    }

    @Test("a titled rule moved and renamed leaves the holder's")
    func movedRule() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        let from = SpaceRuleRow(app: Self.app, fragment: "Work")
        let to = SpaceRuleRow(app: Self.app, fragment: "Job")
        model.moveSpaceRule(from: from, to: to) {
            SpaceRuleEdit.setFragment("Job", of: from, in: &$0)
        }
        let rules = model.encodedReach?.titledAppRules
        #expect(rules?.resolved(for: "Work") == [to.key: "Five"])
        #expect(rules?.resolved(for: "Home") == [Self.titled: "5"])
    }

    @Test("a rename onto a deleted Space's name reaches the same")
    func ontoADeletedName() throws {
        let model = try makeModel()
        model.config.removeSpace("1")
        #expect(model.renameSpace(from: "5", to: "1"))
        #expect(model.spaceRenamesToCarry.isEmpty)
        #expect(held(model, "Work") == all("1"))
        #expect(held(model, "Home") == all("5"))
    }

    @Test("the change count sees the rename's reach at once")
    func countIsCurrent() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        let counted = model.draftChangeCount
        model.recomputeDirty()
        #expect(model.draftChangeCount == counted)
    }

    @Test(
        "a renamed lineup keeps its shortcut and gesture elsewhere",
        arguments: [true, false]
    )
    func lineup(_ isHeld: Bool) throws {
        let model = try makeModel(
            homeLineup: isHeld ? "Focus" : nil,
            shown: LineupLuaArg.focus("Focus")
        )
        #expect(model.renameLineup(from: "Focus", to: "Deep"))
        let deep = LineupLuaArg.focus("Deep")
        #expect(Array(held(model, "Work").suffix(2)) == [deep, deep])
        let home = isHeld ? LineupLuaArg.focus("Focus") : deep
        #expect(Array(held(model, "Home").suffix(2)) == [home, home])
    }

    /// A rename written without a draft (#4362, #4435) takes
    /// `carryRenames`, which writes what the draft's own encode does.
    @Test(
        "the rename alone writes what a Save does",
        arguments: [true, false],
        ["Space", "lineup", "leftover Space row", "leftover lineup row"]
    )
    func oneAnswer(_ isHeld: Bool, _ what: String) throws {
        let isLineup = what.contains("lineup")
        func show(_ name: String) -> String {
            isLineup ? LineupLuaArg.focus(name) : Self.focus(name)
        }
        let model = try makeModel(
            home: isHeld ? ["1", "5"] : ["1"],
            homeLineup: isHeld ? "Focus" : nil,
            shown: show(isLineup ? "Focus" : "5"),
            // The file may hold either kind; a page files them alike.
            kind: .custom,
            beside: what.contains("leftover")
                ? [
                    KeyBinding(
                        combo: "ctrl+alt+f",
                        lua: show(isLineup ? "Deep" : "Five"),
                        kind: .navigation
                    )
                ] : []
        )
        var alone = try #require(model.layeredReach)
        if isLineup {
            #expect(model.renameLineup(from: "Focus", to: "Deep"))
        } else {
            #expect(model.renameSpace(from: "5", to: "Five"))
        }
        alone.carryRenames(
            isLineup
                ? PageRenames(lineups: ["Focus": "Deep"])
                : PageRenames(spaces: ["5": "Five"]),
            editing: "Work",
            isLoaded: true
        )
        let saved = try #require(model.encodedReach)
        #expect(alone.appRules == saved.appRules)
        #expect(alone.titledAppRules == saved.titledAppRules)
        #expect(alone.gestures == saved.gestures)
        // A page writes a label no file had; a rename only rewords one.
        func rows(_ reach: RuleReachSnapshot, _ name: String) -> [String] {
            reach.keyLayers.rows(for: name).map {
                let label = isLineup ? $0.binding.label : ""
                return "\($0.binding.combo) \($0.binding.lua) \(label)"
            }
        }
        for name in ["Work", "Home"] {
            #expect(rows(alone, name) == rows(saved, name), "\(name)")
        }
        #expect(
            alone.keyBase.flatMap(\.bindings).map(\.lua)
                == saved.keyBase.flatMap(\.bindings).map(\.lua)
        )
    }
}

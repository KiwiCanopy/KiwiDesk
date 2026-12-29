import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A rule or a gesture moved to another key goes from the profiles the
/// row is written in, and every other one keeps what it had (#4419).
@Suite("a moved rule leaves the unticked profiles theirs", .serialized)
@MainActor
struct RuleMoveReachTests {
    static let app = "com.example.notes"
    static let work = SpaceRuleRow(app: app, fragment: "Work")
    static let job = SpaceRuleRow(app: app, fragment: "Job")
    static let bare = SpaceRuleRow(app: app, fragment: nil)
    static let click = GestureKey(.rightClick, [.control])
    static let moved = GestureKey(.rightClick, [.option])
    static let third = GestureKey(.rightClick, [.shift])
    static let one = GestureAction.run(
        LuaAction(lua: "KiwiDesk.reload_config()", kind: .custom)
    )
    static let two = GestureAction.run(
        LuaAction(lua: "KiwiDesk.retile()", kind: .custom)
    )

    /// Work loaded, Home and Travel stored, the titled rule and the
    /// gesture shared; `homeLeavesOut` keeps both off Home.
    static func makeModel(
        homeLeavesOut: Bool = false,
        editing: String? = nil
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.titledAppRules = [work.key: "1"]
        config.floatRules = ["\(app):Foo"]
        config.gesture[KeyLayer.defaultName][click] = .bound(one)
        config.gesture[KeyLayer.defaultName][moved] = .bound(two)
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work"))
        var home = profile("Home")
        if homeLeavesOut {
            home.titledAppRules = AppRuleOverride(rules: [work.key: nil])
            home.gesture = LayerGestures(
                defaultLayer: GestureMap([click: .unbound])
            )
        }
        try core.profiles.write(home)
        try core.profiles.write(profile("Travel"))
        let model = makeTestModel(core: core)
        if let editing { model.target = .storedProfile(editing) }
        model.reload()
        return model
    }

    static func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    func save(_ model: SettingsModel) {
        model.updateActiveProfile()
        model.reload()
    }

    func titled(
        _ model: SettingsModel,
        _ name: String
    ) -> [String: SpaceID] {
        model.encodedReach?.titledAppRules.resolved(for: name) ?? [:]
    }

    func gesture(
        _ model: SettingsModel,
        _ key: GestureKey,
        _ name: String
    ) -> GestureAction? {
        model.encodedReach?.gestures.resolved(
            model.gestureReachKey(key),
            for: name
        )
    }

    func rename(
        _ model: SettingsModel,
        from: SpaceRuleRow = work,
        to: SpaceRuleRow = job
    ) {
        model.moveSpaceRule(from: from, to: to) {
            SpaceRuleEdit.setFragment(to.fragment ?? "", of: from, in: &$0)
        }
    }

    /// All profiles and Travel unticked, Home left ticked.
    func untickTravel(
        _ model: SettingsModel,
        _ family: RuleFamily,
        _ key: String
    ) {
        model.setAllProfiles(family, key, false)
        model.setProfile(family, key, "Travel", false)
    }

    @Test("a renamed Space rule stays in the unticked profile")
    func renamedRule() throws {
        let model = try Self.makeModel()
        untickTravel(model, .titledSpace, Self.work.key)
        rename(model)
        save(model)
        #expect(titled(model, "Work") == [Self.job.key: "1"])
        #expect(titled(model, "Home") == [Self.job.key: "1"])
        #expect(titled(model, "Travel") == [Self.work.key: "1"])
    }

    @Test("a stored page's rename reaches the ticked profiles alone")
    func renamedOnAStoredPage() throws {
        let model = try Self.makeModel(editing: "Travel")
        model.setAllProfiles(.titledSpace, Self.work.key, false)
        model.setProfile(.titledSpace, Self.work.key, "Home", false)
        rename(model)
        model.saveEditedProfile()
        #expect(titled(model, "Travel") == [Self.job.key: "1"])
        #expect(titled(model, "Work") == [Self.job.key: "1"])
        #expect(titled(model, "Home") == [Self.work.key: "1"])
    }

    @Test("a gesture on new keys stays on the old in the unticked one")
    func rekeyedGesture() throws {
        let model = try Self.makeModel()
        untickTravel(model, .gesture, model.gestureReachKey(Self.click))
        #expect(model.rekeyGesture(Self.click, to: Self.third))
        save(model)
        for name in ["Work", "Home"] {
            #expect(gesture(model, Self.click, name) == nil, "\(name)")
            #expect(gesture(model, Self.third, name) == Self.one, "\(name)")
        }
        #expect(gesture(model, Self.click, "Travel") == Self.one)
        #expect(gesture(model, Self.third, "Travel") == nil)
    }

    @Test("a profile that left the old one out gets no new one")
    func leftOutStaysOut() throws {
        let model = try Self.makeModel(homeLeavesOut: true)
        rename(model)
        #expect(model.rekeyGesture(Self.click, to: Self.third))
        save(model)
        #expect(titled(model, "Home").isEmpty)
        #expect(gesture(model, Self.click, "Home") == nil)
        #expect(gesture(model, Self.third, "Home") == nil)
        #expect(titled(model, "Travel") == [Self.job.key: "1"])
        #expect(gesture(model, Self.third, "Travel") == Self.one)
    }

    @Test("a profile ticked before the rename has the new rule alone")
    func tickedThenRenamed() throws {
        let model = try Self.makeModel(homeLeavesOut: true)
        model.setProfile(.titledSpace, Self.work.key, "Home", true)
        rename(model)
        save(model)
        #expect(titled(model, "Home") == [Self.job.key: "1"])
    }

    @Test("a tick after the rename decides too")
    func tickedAfterTheRename() throws {
        let model = try Self.makeModel()
        untickTravel(model, .titledSpace, Self.work.key)
        rename(model)
        model.setProfile(.titledSpace, Self.job.key, "Travel", true)
        save(model)
        #expect(titled(model, "Travel") == [Self.job.key: "1"])
    }

    @Test("a rename and back leaves nothing to save")
    func renamedBack() throws {
        let model = try Self.makeModel()
        let clean = model.encodedReach
        let third = SpaceRuleRow(app: Self.app, fragment: "Third")
        rename(model)
        rename(model, from: Self.job, to: third)
        #expect(model.reachEdits.origins.count == 1)
        rename(model, from: third, to: Self.work)
        #expect(model.reachEdits == RuleReachEdits())
        #expect(model.encodedReach == clean)
    }

    @Test("the trash of a renamed rule takes the old from the ticked")
    func renamedThenTrashed() throws {
        let model = try Self.makeModel()
        untickTravel(model, .titledSpace, Self.work.key)
        rename(model)
        model.removeSpaceRule(Self.job, .everywhere)
        save(model)
        #expect(titled(model, "Work").isEmpty)
        #expect(titled(model, "Home").isEmpty)
        #expect(titled(model, "Travel") == [Self.work.key: "1"])
    }

    @Test("a titled rule turned bare stays titled in the unticked one")
    func turnedBare() throws {
        let model = try Self.makeModel()
        untickTravel(model, .titledSpace, Self.work.key)
        model.moveSpaceRule(from: Self.work, to: Self.bare) {
            SpaceRuleEdit.makeBare(Self.work, in: &$0)
        }
        save(model)
        let apps = model.encodedReach?.appRules
        for name in ["Work", "Home"] {
            #expect(titled(model, name).isEmpty, "\(name)")
            #expect(apps?.resolved(for: name) == [Self.app: "1"], "\(name)")
        }
        #expect(titled(model, "Travel") == [Self.work.key: "1"])
        #expect(apps?.resolved(for: "Travel").isEmpty == true)
    }

    @Test("two gestures swap their keys in the ticked profiles")
    func swappedGestures() throws {
        let model = try Self.makeModel(editing: "Home")
        for key in [Self.click, Self.moved] {
            untickTravel(model, .gesture, model.gestureReachKey(key))
        }
        #expect(model.rekeyGesture(Self.click, to: Self.third))
        #expect(model.rekeyGesture(Self.moved, to: Self.click))
        #expect(model.rekeyGesture(Self.third, to: Self.moved))
        model.saveEditedProfile()
        for name in ["Work", "Home"] {
            #expect(gesture(model, Self.click, name) == Self.two, "\(name)")
            #expect(gesture(model, Self.moved, name) == Self.one, "\(name)")
        }
        #expect(gesture(model, Self.click, "Travel") == Self.one)
        #expect(gesture(model, Self.moved, "Travel") == Self.two)
    }

    @Test("a new rule on the key given up starts on this page alone")
    func newRuleOnTheOldKey() throws {
        let model = try Self.makeModel()
        untickTravel(model, .titledSpace, Self.work.key)
        rename(model)
        model.config.titledAppRules[Self.work.key] = "2"
        save(model)
        #expect(titled(model, "Work")[Self.work.key] == "2")
        #expect(titled(model, "Home") == [Self.job.key: "1"])
        #expect(titled(model, "Travel") == [Self.work.key: "1"])
    }

    @Test("a renamed layer keeps where its moved gesture came from")
    func renamedLayer() {
        let old = ReachSubject(
            family: .gesture,
            key: LayerGestureKey("media", Self.click).spelling
        )
        let new = ReachSubject(
            family: .gesture,
            key: LayerGestureKey("media", Self.third).spelling
        )
        var edits = RuleReachEdits()
        edits.origins = [new: old]
        LayerGesturePicks.renamed(&edits, from: "media", to: "music")
        #expect(
            edits.origins == [
                ReachSubject(
                    family: .gesture,
                    key: LayerGestureKey("music", Self.third).spelling
                ): ReachSubject(
                    family: .gesture,
                    key: LayerGestureKey("music", Self.click).spelling
                )
            ]
        )
        LayerGesturePicks.deleted(&edits, layer: "music")
        #expect(edits.origins.isEmpty)
    }

    // MARK: - ↺

    @Test("the new row's revert leaves the old gone where it was ticked")
    func revertedNewRow() throws {
        let model = try Self.makeModel()
        let clean = model.encodedReach
        untickTravel(model, .titledSpace, Self.work.key)
        rename(model)
        SettingsRevertRegister.revertSubject(
            model,
            .titledSpace,
            Self.job.key
        )
        #expect(model.reachEdits.origins.isEmpty)
        #expect(titled(model, "Work").isEmpty)
        #expect(titled(model, "Travel") == [Self.work.key: "1"])
        SettingsRevertRegister.revertSubject(
            model,
            .titledSpace,
            Self.work.key
        )
        #expect(model.encodedReach == clean)
    }

    @Test("a re-keyed gesture's revert leaves nothing to save")
    func revertedGesture() throws {
        let model = try Self.makeModel()
        let clean = model.encodedReach
        #expect(model.rekeyGesture(Self.click, to: Self.third))
        for key in [Self.third, Self.click] {
            SettingsRevertRegister.revertSubject(
                model,
                .gesture,
                model.gestureReachKey(key)
            )
        }
        #expect(model.reachEdits.origins.isEmpty)
        #expect(model.encodedReach == clean)
    }

    // MARK: - Rules gone with no answer

    @Test("a Float rule's last title goes from the ticked profiles")
    func lastFloatTitle() throws {
        let model = try Self.makeModel()
        untickTravel(model, .float, Self.app)
        model.config.floatRules = []
        save(model)
        let floats = try #require(model.encodedReach?.floatRules)
        #expect(floats.resolved(Self.app, for: "Work") == nil)
        #expect(floats.resolved(Self.app, for: "Home") == nil)
        #expect(
            floats.resolved(Self.app, for: "Travel") == ["\(Self.app):foo"]
                || floats.resolved(Self.app, for: "Travel")
                    == ["\(Self.app):Foo"]
        )
    }
}

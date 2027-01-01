import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A rule or a gesture moved to another key in the same draft as a rename
/// (#4441, ▸ Ruling): the move carries the row's reach, which is no tick.
extension SpaceRenameReachTests {
    enum Moved: CaseIterable { case rule, titledRule, gesture }

    private static let otherApp = "com.example.mail"
    private static let otherTitled = "com.example.notes:Job"
    private static let otherClick = GestureKey(.rightClick, [.option])

    private func move(_ what: Moved, _ model: SettingsModel) {
        switch what {
        case .rule:
            model.moveSpaceRule(
                from: SpaceRuleRow(app: Self.app, fragment: nil),
                to: SpaceRuleRow(app: Self.otherApp, fragment: nil)
            ) {
                $0.appRules[Self.otherApp] =
                    $0.appRules.removeValue(forKey: Self.app)
            }
        case .titledRule:
            model.moveSpaceRule(
                from: SpaceRuleRow(app: Self.app, fragment: "Work"),
                to: SpaceRuleRow(app: Self.app, fragment: "Job")
            ) {
                $0.titledAppRules[Self.otherTitled] =
                    $0.titledAppRules.removeValue(forKey: Self.titled)
            }
        case .gesture:
            #expect(model.rekeyGesture(Self.click, to: Self.otherClick))
        }
    }

    /// The Space `profile` has the row on, under its old key and its new.
    private func found(
        _ what: Moved,
        _ model: SettingsModel,
        _ profile: String
    ) -> [String?] {
        guard let reach = model.encodedReach else { return [] }
        func gesture(_ key: GestureKey) -> String? {
            reach.gestures.resolved(model.gestureReachKey(key), for: profile)?
                .luaBodies.first
                .flatMap { SpaceLuaArg.target(of: $0)?.space.raw }
        }
        switch what {
        case .rule:
            return [Self.app, Self.otherApp].map {
                reach.appRules.resolved($0, for: profile)?.raw
            }
        case .titledRule:
            return [Self.titled, Self.otherTitled].map {
                reach.titledAppRules.resolved(
                    AppTitleRule.normalizedRule($0),
                    for: profile
                )?.raw
            }
        case .gesture:
            return [gesture(Self.click), gesture(Self.otherClick)]
        }
    }

    private func edit(
        _ what: Moved,
        _ model: SettingsModel,
        renamedFirst: Bool
    ) {
        if !renamedFirst { move(what, model) }
        #expect(model.renameSpace(from: "5", to: "Five"))
        if renamedFirst { move(what, model) }
    }

    @Test(
        "a moved and renamed row leaves the holder's",
        arguments: Moved.allCases,
        [true, false]
    )
    func movedKeepsTheHolders(_ what: Moved, _ renamedFirst: Bool) throws {
        for editing in [nil, "Home"] {
            let model = try makeModel(editing: editing)
            edit(what, model, renamedFirst: renamedFirst)
            let page = editing ?? "Work"
            let other = editing == nil ? "Home" : "Work"
            #expect(found(what, model, page) == [nil, "Five"], "\(page)")
            #expect(found(what, model, other) == ["5", nil], "\(page)")
            if editing == nil {
                model.updateActiveProfile()
            } else {
                model.saveEditedProfile()
            }
            #expect(found(what, model, page) == [nil, "Five"], "\(page)")
            #expect(found(what, model, other) == ["5", nil], "\(page)")
        }
    }

    @Test(
        "Save as new profile moves the row and renames it in the new one",
        arguments: Moved.allCases,
        [true, false]
    )
    func copyOfAMoved(_ what: Moved, _ renamedFirst: Bool) throws {
        let model = try makeModel()
        edit(what, model, renamedFirst: renamedFirst)
        model.saveAsNewProfile(named: "Copy")
        #expect(found(what, model, "Copy") == [nil, "Five"])
        #expect(found(what, model, "Work") == [nil, "5"])
        #expect(found(what, model, "Home") == [nil, "5"])
    }

    @Test("a tick wins over the rename, set ahead of the move or after it")
    func tickOnAMoved() throws {
        for ticksFirst in [true, false] {
            let model = try makeModel()
            #expect(model.renameSpace(from: "5", to: "Five"))
            if ticksFirst { model.setAllProfiles(.space, Self.app, true) }
            move(.rule, model)
            if !ticksFirst {
                model.setAllProfiles(.space, Self.otherApp, true)
            }
            #expect(found(.rule, model, "Home") == [nil, "Five"])
            // Back to the same tick, not to no tick.
            model.setProfile(.space, Self.otherApp, "Home", true)
            model.setProfile(.space, Self.otherApp, "Home", false)
            #expect(found(.rule, model, "Home") == [nil, "Five"])
        }
    }

    @Test("a tick outlives a move and the rename after it")
    func tickMoveRename() throws {
        let model = try makeModel()
        model.setAllProfiles(.space, Self.app, false)
        model.setProfile(.space, Self.app, "Home", false)
        model.setAllProfiles(.space, Self.app, true)
        // The tick that equals a new rule's reach.
        try #require(
            model.reachEdits.reach[.space]?[Self.app]
                == .shared(joining: [])
        )
        move(.rule, model)
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(found(.rule, model, "Home") == [nil, "Five"])
    }

    private func revert(
        _ what: Moved,
        _ model: SettingsModel,
        old: Bool,
        ownRow: Bool = false
    ) {
        let (family, key): (RuleFamily, String) =
            switch what {
            case .rule: (.space, old ? Self.app : Self.otherApp)
            case .titledRule:
                (.titledSpace, old ? Self.titled : Self.otherTitled)
            case .gesture:
                (
                    .gesture,
                    model.gestureReachKey(old ? Self.click : Self.otherClick)
                )
            }
        guard ownRow else {
            SettingsRevertRegister.revertSubject(
                model,
                family,
                family.key(key)
            )
            return
        }
        // The page's own change row goes through its key's writer.
        let writer: SettingKey =
            switch what {
            case .rule: .appRules(.appRules)
            case .titledRule: .appRules(.titledAppRules)
            case .gesture: .shortcuts(.gestureBindings)
            }
        SettingsRevertRegister.writers[writer]?.apply(model, key)
    }

    @Test(
        "the revert of a moved and renamed row leaves the holder's",
        arguments: Moved.allCases,
        [nil, "Home"]
    )
    func revertedMove(_ what: Moved, _ editing: String?) throws {
        let page = editing ?? "Work"
        let other = editing == nil ? "Home" : "Work"
        // The new row: its old rule goes from the page's profile alone.
        let model = try makeModel(editing: editing)
        edit(what, model, renamedFirst: false)
        revert(what, model, old: false)
        #expect(found(what, model, page) == [nil, nil])
        #expect(found(what, model, other) == ["5", nil])
        // The old one: the row it was stays the page's own.
        let back = try makeModel(editing: editing)
        edit(what, back, renamedFirst: false)
        revert(what, back, old: true)
        #expect(found(what, back, page).last == "Five")
        #expect(found(what, back, other) == ["5", nil])
    }

    /// The new row's key has a stored rule, which its revert brings back.
    @Test(
        "the revert of a row moved onto a stored key",
        arguments: Moved.allCases,
        [nil, "Home"]
    )
    func revertedOntoAStoredKey(
        _ what: Moved,
        _ editing: String?
    ) throws {
        for ownRow in [false, true] {
            let model = try makeModel(editing: editing) {
                $0.appRules[Self.otherApp] = "1"
                $0.titledAppRules[Self.otherTitled] = "1"
                $0.gesture[KeyLayer.defaultName][Self.otherClick] = .bound(
                    .run(LuaAction(lua: Self.focus("1"), kind: .custom))
                )
            }
            trashOther(what, model)
            edit(what, model, renamedFirst: false)
            revert(what, model, old: false, ownRow: ownRow)
            let page = editing ?? "Work"
            let other = editing == nil ? "Home" : "Work"
            #expect(found(what, model, page) == [nil, "1"], "\(ownRow)")
            #expect(found(what, model, other) == ["5", "1"], "\(ownRow)")
        }
    }

    /// The rule on the key `move` goes to leaves the page's profile.
    private func trashOther(_ what: Moved, _ model: SettingsModel) {
        switch what {
        case .rule:
            model.recordRemoval(.space, Self.otherApp, .here)
            model.config.appRules[Self.otherApp] = nil
        case .titledRule:
            model.recordRemoval(.titledSpace, Self.otherTitled, .here)
            model.config.titledAppRules[Self.otherTitled] = nil
        case .gesture:
            model.recordRemoval(
                .gesture,
                model.gestureReachKey(Self.otherClick),
                .here
            )
            model.config.gesture[KeyLayer.defaultName][Self.otherClick] = nil
        }
    }

    /// The move alone reaches another profile, which a copy can't carry.
    @Test("a copy waits on a carried reach, renamed or not")
    func copyWaits() throws {
        let model = try makeModel(editing: "Home")
        move(.rule, model)
        #expect(model.copyWaitsOnReach)
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(model.copyWaitsOnReach)
    }

    /// Home left the rule on the new key out, so the tick changes Home's
    /// file alone there; the old key still leaves the shared rules.
    @Test("a copy waits on a moved row ticked again")
    func copyWaitsOnATickedMove() throws {
        let model = try makeModel(editing: "Home") {
            $0.appRules[Self.otherApp] = "5"
        }
        var home = try model.core.profiles.read(name: "Home")
        home.appRules = AppRuleOverride(rules: [Self.otherApp: nil])
        try model.core.profiles.write(home)
        model.reload()
        #expect(model.config.appRules[Self.otherApp] == nil)
        move(.rule, model)
        model.setAllProfiles(.space, Self.otherApp, false)
        model.setAllProfiles(.space, Self.otherApp, true)
        #expect(model.copyWaitsOnReach)
    }

    /// The rules landed under the new name, which another profile has.
    @Test("a second rename after a half landed Save starts from the files")
    func renamedAfterAHalfSave() throws {
        let (before, after) = ("com.example.before", "com.example.after")
        let model = try makeModel(
            work: ["1", "Five"],
            home: ["1", "5"],
            editing: "Home",
            rules: [before: "1", after: "1"]
        )
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.appRules[before] = "Five"
        #expect(model.saveRuleReach() == .landed)
        model.adoptRuleHalf()
        model.config.appRules[after] = "Five"
        #expect(model.renameSpace(from: "Five", to: "Six"))
        func rule(_ app: String, _ profile: String) -> SpaceID? {
            model.encodedReach?.appRules.resolved(app, for: profile)
        }
        for app in [Self.app, before, after] {
            #expect(rule(app, "Home") == "Six", "\(app)")
        }
        #expect(rule(Self.app, "Work") == "Five")
        #expect(rule(before, "Work") == "Five")
        // Set by hand since: an edit like any other.
        #expect(rule(after, "Work") == "Six")
        #expect(held(model, "Work")[3] == Self.focus("Five"))
    }
}

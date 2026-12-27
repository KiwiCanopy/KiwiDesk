import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile ticked in a row's checklist is an unsaved change of its
/// own, for every rule family (#4381): the draft reads dirty, the
/// save pill lists it once, and its ↺ takes the tick back. An
/// ordinary edit every profile follows still reads as one row.
@Suite("A reach tick is an unsaved change (#4381)", .serialized)
@MainActor
struct ReachTickDirtyTests {
    private static let mail = "com.apple.mail"
    private static let titled = "com.apple.mail:Inbox"
    private static let gesture = GestureKey(.rightClick, [.control])
    private static let lua = "KiwiDesk.reload_config()"

    /// One checklist: a family and a subject it keys.
    struct Row: CustomTestStringConvertible {
        let family: RuleFamily
        let subject: String
        var testDescription: String { "\(family) \(subject)" }
    }

    /// Every family's rows; a family with several settings lists each.
    nonisolated static let rows: [Row] =
        [
            Row(family: .space, subject: "com.apple.mail"),
            Row(family: .titledSpace, subject: "com.apple.mail:Inbox"),
            Row(family: .float, subject: "com.apple.mail"),
            Row(family: .tile, subject: "com.apple.mail"),
            Row(family: .key, subject: "KiwiDesk.reload_config()"),
            Row(
                family: .gesture,
                subject: GestureKey(.rightClick, [.control]).spelling
            ),
            Row(
                family: .history,
                subject: RuleReachTable<SpaceHistoryKind>.spaceHistoryKey
            ),
            Row(
                family: .wrap,
                subject: RuleReachTable<FocusWrap>.focusWrapKey
            ),
            Row(
                family: .cycle,
                subject: RuleReachTable<[LayoutMode]>.modeCycleKey
            ),
            Row(
                family: .autoFloat,
                subject: RuleReachTable<Bool>.floatAutomaticallyKey
            ),
            Row(
                family: .tilingStart,
                subject: RuleReachTable<Bool>.tilingStartKey
            ),
            Row(
                family: .tilingOffHides,
                subject: RuleReachTable<Bool>.offHidesBordersKey
            ),
            Row(
                family: .tilingOffHides,
                subject: RuleReachTable<Bool>.offHidesBarsKey
            ),
        ]
        + ScrollGestureField.allCases.map {
            Row(family: .scroll, subject: $0.rawValue)
        }

    private func model(
        base: (inout GuiConfig) -> Void = { _ in },
        work: (inout Profile) -> Void = { _ in },
        others: (inout Profile) -> Void = { _ in }
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        base(&config)
        try core.guiConfigStore.save(config)
        var loaded = profile("Work")
        work(&loaded)
        try core.profiles.save(loaded)
        for name in ["Home", "Away"] {
            var stored = profile(name)
            others(&stored)
            try core.profiles.write(stored)
        }
        // Live runs what the loaded profile holds, or the pill's live
        // rows narrate the difference.
        core.tiler.settings.tiling = loaded.settings.tiling
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    private func binding(_ combo: String) -> KeyLayer {
        KeyLayer(
            name: KeyLayer.defaultName,
            bindings: [KeyBinding(combo: combo, lua: Self.lua, kind: .custom)]
        )
    }

    /// Work's own value where Home and Away follow the base.
    private func ownValue(_ row: Row, _ work: inout Profile) {
        switch row.family {
        case .space:
            work.appRules = AppRuleOverride(rules: [Self.mail: "1"])
        case .titledSpace:
            work.titledAppRules = AppRuleOverride(rules: [Self.titled: "1"])
        case .float:
            work.floatRules = RuleListOverride(rules: [Self.mail: true])
        case .tile:
            work.tileRules = RuleListOverride(rules: [Self.mail: true])
        case .key:
            work.layers = KeyLayerOverride(layers: [binding("ctrl+alt+p")])
        case .gesture:
            work.gesture = LayerGestures(
                defaultLayer: GestureMap([
                    Self.gesture: .bound(
                        .run(LuaAction(lua: Self.lua, kind: .custom))
                    )
                ])
            )
        case .history: work.spaceHistory = other(.defaultKind)
        case .wrap: work.focusWrap = other(.defaultMode)
        case .cycle: work.modeCycle = [.stack, .monocle]
        case .autoFloat: work.floatAutomatically = false
        case .tilingStart: work.settings.tiling.start = false
        case .tilingOffHides:
            if row.subject == RuleReachTable<Bool>.offHidesBarsKey {
                work.settings.tiling.offHidesBars = true
            } else {
                work.settings.tiling.offHidesBorders = true
            }
        case .scroll:
            switch ScrollGestureField(rawValue: row.subject) {
            case .longSwipes:
                work.scrollGesture = ScrollGestureOverride(
                    longSwipes: !ScrollGestureBase.defaults.longSwipes
                )
            case .naturalMouse:
                work.scrollGesture = ScrollGestureOverride(naturalMouse: .off)
            case .naturalTrackpad:
                work.scrollGesture = ScrollGestureOverride(
                    naturalTrackpad: .off
                )
            case nil: Issue.record("no such field: \(row.subject)")
            }
        }
    }

    /// The base rule a keyed family needs before its value can change.
    private func sharedRule(_ row: Row, _ config: inout GuiConfig) {
        switch row.family {
        case .space: config.appRules = [Self.mail: "1"]
        case .titledSpace: config.titledAppRules = [Self.titled: "1"]
        case .key: config.layers = [binding("ctrl+alt+p")]
        case .gesture:
            config.gesture[KeyLayer.defaultName][Self.gesture] = .bound(
                .run(LuaAction(lua: Self.lua, kind: .custom))
            )
        // An app's list changes by one rule leaving for no rule.
        case .float: config.floatRules = [Self.titled]
        default: break
        }
    }

    /// The same setting changed on the page, everyone following.
    private func edit(_ row: Row, _ config: inout GuiConfig) {
        switch row.family {
        case .space: config.appRules[Self.mail] = "2"
        case .titledSpace: config.titledAppRules[Self.titled] = "2"
        case .key: config.layers[0].bindings[0].combo = "ctrl+alt+o"
        case .gesture:
            config.gesture[KeyLayer.defaultName][Self.gesture] = .bound(
                .run(LuaAction(lua: "KiwiDesk.cycle_mode()", kind: .custom))
            )
        case .float: config.floatRules.append("com.apple.mail:Drafts")
        case .tile: config.tileRules = [Self.mail]
        case .history: config.spaceHistory = other(config.spaceHistory)
        case .wrap: config.focusWrap = other(config.focusWrap)
        case .cycle: config.modeCycle = [.stack, .monocle]
        case .autoFloat: config.floatAutomatically.toggle()
        case .tilingStart: config.settings.tiling.start = false
        case .tilingOffHides:
            if row.subject == RuleReachTable<Bool>.offHidesBarsKey {
                config.settings.tiling.offHidesBars = true
            } else {
                config.settings.tiling.offHidesBorders = true
            }
        case .scroll:
            switch ScrollGestureField(rawValue: row.subject) {
            case .longSwipes: config.scrollGesture.longSwipes.toggle()
            case .naturalMouse: config.scrollGesture.naturalMouse = .off
            case .naturalTrackpad:
                config.scrollGesture.naturalTrackpad = .off
            case nil: Issue.record("no such field: \(row.subject)")
            }
        }
    }

    private func other(_ kind: SpaceHistoryKind) -> SpaceHistoryKind {
        kind == .perScreen ? .allScreens : .perScreen
    }

    private func other(_ wrap: FocusWrap) -> FocusWrap {
        wrap == .allScreens ? .thisScreen : .allScreens
    }

    /// The checklist's own subject; a shortcut's is its row's id.
    private func subject(_ row: Row, in model: SettingsModel) -> String {
        guard row.family == .key else { return row.subject }
        return model.rowID(
            RuleReachTable<String>.keyID(
                layer: KeyLayer.defaultName,
                lua: row.subject
            )
        )
    }

    private func tick(_ row: Row, in model: SettingsModel) {
        model.setProfile(row.family, subject(row, in: model), "Home", true)
    }

    @Test("every rule family has a row here")
    func everyFamilyIsHere() {
        #expect(
            Set(Self.rows.map(\.family))
                == Set(RuleFamily.allCases)
        )
        #expect(
            Set(RuleFamilyField.all.map(\.family))
                == Set(RuleFamily.allCases)
        )
    }

    @Test("a tick alone is one unsaved change", arguments: rows)
    func tickIsDirty(_ row: Row) throws {
        let model = try model(work: { ownValue(row, &$0) })
        #expect(!model.isDirty)
        #expect(SettingsDiffRowSource.rows(for: model).isEmpty)

        tick(row, in: model)
        #expect(model.isDirty)
        let listed = SettingsDiffRowSource.rows(for: model)
        #expect(listed.count == 1, "\(listed.map(\.label))")
        #expect(listed.first?.label.contains("Home") == true)
        #expect(listed.first?.oldValue != listed.first?.newValue)
    }

    @Test("the tick's row takes it back", arguments: rows)
    func tickReverts(_ row: Row) throws {
        let model = try model(work: { ownValue(row, &$0) })
        tick(row, in: model)
        let listed = try #require(
            SettingsDiffRowSource.rows(for: model).first
        )
        #expect(model.canRevert(listed))
        model.revert(listed)
        #expect(!model.isDirty)
        #expect(SettingsDiffRowSource.rows(for: model).isEmpty)
    }

    /// Every profile holds the value itself, so only the shared one
    /// moves: a profile made later is the sole one it reaches.
    @Test("All profiles alone is one unsaved change", arguments: rows)
    func allProfilesIsDirty(_ row: Row) throws {
        let model = try model(
            work: { ownValue(row, &$0) },
            others: { ownValue(row, &$0) }
        )
        #expect(!model.isDirty)
        model.setAllProfiles(row.family, subject(row, in: model), true)
        #expect(model.isDirty)
        let listed = SettingsDiffRowSource.rows(for: model)
        #expect(listed.count == 1, "\(listed.map(\.label))")
        model.revert(try #require(listed.first))
        #expect(!model.isDirty)
    }

    /// `tiling.set_start` lasts the session: the page follows it, and
    /// no other profile's value moves with it.
    @Test("a session start value reaches no other profile")
    func sessionStartIsNoReach() throws {
        let model = try model()
        #expect(
            model.core.execute("tiling.set_start", args: [.bool(false)])
                .isSuccess
        )
        model.liveSettingsMoved()
        // Vacuity: the page did follow live.
        #expect(model.config.settings.tiling.start == false)
        #expect(model.reachDiffRows().isEmpty)
        #expect(!model.isDirty)
    }

    @Test("an edit every profile follows is one row", arguments: rows)
    func sharedEditCountsOnce(_ row: Row) throws {
        let model = try model(base: { sharedRule(row, &$0) })
        #expect(!model.isDirty)
        edit(row, &model.config)
        // Vacuity: Home and Away did change with the page.
        #expect(!model.reachDiffRows().isEmpty)
        let listed = SettingsDiffRowSource.rows(for: model)
            // A rule new to the base also says new profiles get it.
            .filter { $0.instance?.hasPrefix("reach.new.") != true }
        #expect(listed.count == 1, "\(listed.map(\.label))")
        #expect(listed.first?.reach == RuleReachWords.allProfiles)
    }

    /// One field's tick goes back though another field of its family
    /// is edited: each settles by its own value.
    @Test("a scroll tick reverts beside another field's edit")
    func scrollFieldsSettleApart() throws {
        let row = Row(
            family: .scroll,
            subject: ScrollGestureField.naturalMouse.rawValue
        )
        let model = try model(work: { ownValue(row, &$0) })
        model.config.scrollGesture.longSwipes.toggle()
        tick(row, in: model)
        let ticked = try #require(
            SettingsDiffRowSource.rows(for: model).first {
                $0.key == .shortcuts(.scrollNaturalMouse)
            }
        )
        model.revert(ticked)
        #expect(model.reachEdits.reach[.scroll]?[row.subject] == nil)
        #expect(
            model.config.scrollGesture != model.cleanConfig.scrollGesture
        )
    }
}

import Foundation
import Testing

@testable import KiwiDeskCore

/// "Save copy as…" keeps the values its source has as its own where
/// they equal the shared ones (#4417).
@Suite("A copy keeps equal own values (#4417)", .serialized)
@MainActor
struct ProfileCopyOwnValueTests {
    private let click = GestureKey(.rightClick, [.control])
    private let reload = GestureEntry.bound(
        .run(LuaAction(lua: "KiwiDesk.reload_config()", kind: .custom))
    )

    private func makeCore() throws -> (KiwiCore, Profile) {
        let core = makeTestCore()
        var shared = GuiConfig()
        shared.spaces = ["1", "2"]
        shared.appRules = ["mail": "1", "chat": "1"]
        shared.titledAppRules = ["mail:Inbox": "2"]
        shared.floatRules = ["zoom", "calc"]
        shared.tileRules = ["notes"]
        shared.scrollGesture.longSwipes = true
        shared.gesture[KeyLayer.defaultName][click] = reload
        try core.guiConfigStore.save(shared)
        var work = Profile(
            name: "Work",
            monitorSets: [MonitorSet(monitors: [])],
            spaces: ["1", "2"],
            spaceModes: [:],
            settings: TilingSettings()
        )
        work.appRules = AppRuleOverride(rules: ["mail": "1"])
        work.titledAppRules = AppRuleOverride(rules: ["mail:Inbox": "2"])
        work.floatRules = RuleListOverride(rules: ["zoom": true])
        work.tileRules = RuleListOverride(rules: ["notes": true])
        work.scrollGesture = ScrollGestureOverride(
            fields: shared.scrollGesture.fields.filter {
                $0.key == ScrollGestureField.longSwipes.rawValue
            }
        )
        work.gesture = LayerGestures(
            defaultLayer: GestureMap([click: reload])
        )
        work.spaceHistory = shared.spaceHistory
        work.modeCycle = shared.modeCycle
        work.focusWrap = shared.focusWrap
        work.floatAutomatically = shared.floatAutomatically
        try core.profiles.write(work)
        return (core, try core.profiles.read(name: "Work"))
    }

    @Test("an unedited copy has every own value of its source")
    func uneditedCopy() throws {
        let (core, work) = try makeCore()
        let page = try core.loadGuiConfig(editing: "Work")
        let name = try core.copyProfile(named: "Work", to: "New", with: page)
        let copy = try core.profiles.read(name: name)
        #expect(copy.appRules == work.appRules)
        #expect(copy.titledAppRules?.rules.count == 1)
        #expect(copy.floatRules == work.floatRules)
        #expect(copy.tileRules == work.tileRules)
        #expect(copy.scrollGesture != nil)
        #expect(copy.scrollGesture == work.scrollGesture)
        #expect(copy.gesture == work.gesture)
        #expect(copy.spaceHistory == work.spaceHistory)
        #expect(copy.modeCycle != nil)
        #expect(copy.modeCycle == work.modeCycle)
        #expect(copy.focusWrap == work.focusWrap)
        #expect(copy.floatAutomatically == work.floatAutomatically)
    }

    /// A new optional field is either kept here and compared above, or
    /// named as one no diff writes.
    @Test("every optional field of a profile has an answer")
    func everyFieldIsAnswered() throws {
        let kept: Set<String> = [
            "appRules", "titledAppRules", "floatRules", "tileRules",
            "scrollGesture", "gesture", "spaceHistory", "modeCycle",
            "focusWrap", "floatAutomatically",
        ]
        // Shortcuts follow what they copy (#4299); the rest are no diff.
        let others: Set<String> = [
            "layers", "ignoreRules", "look", "lensReach", "lineups",
            "fallbackSpace", "dormantScreenCounts",
        ]
        let fields = Mirror(reflecting: try makeCore().1).children.filter {
            Mirror(reflecting: $0.value).displayStyle == .optional
        }.compactMap(\.label)
        #expect(Set(fields) == kept.union(others))
    }

    @Test("a value the page changed or dropped is not put back")
    func editedCopy() throws {
        let (core, _) = try makeCore()
        var page = try core.loadGuiConfig(editing: "Work")
        page.appRules["mail"] = "2"
        page.titledAppRules = [:]
        page.floatRules = ["calc"]
        page.scrollGesture.longSwipes = false
        page.gesture[KeyLayer.defaultName][click] = nil
        let name = try core.copyProfile(named: "Work", to: "New", with: page)
        let copy = try core.profiles.read(name: name)
        #expect(copy.appRules?.rules == ["mail": "2"])
        #expect(copy.titledAppRules?.rules.values.first == .some(nil))
        #expect(copy.floatRules == RuleListOverride(rules: ["zoom": nil]))
        #expect(
            copy.scrollGesture?.longSwipes == false
        )
        #expect(copy.gesture?[KeyLayer.defaultName][click] != reload)
    }
}

@Suite("A float rule's own values on a Save (#4417)")
struct FloatOwnValueTests {
    /// Two rules of one app are one value to the table (#4417).
    @Test("An own float rule equal to a shared one outlives an added one")
    func floatKeepsAnEqualOwnRule() {
        let own = RuleListOverride(rules: ["zoom": true])
        var t = RuleReachTable<[String]>.floatRules(
            base: ["zoom"],
            overrides: [("Work", own)]
        )
        t.apply(
            "zoom",
            value: ["zoom", "zoom:Share"],
            reach: .listed(["Work"]),
            editing: "Work"
        )
        #expect(
            t.floatRuleOverride(for: "Work", original: own)
                == RuleListOverride(rules: ["zoom": true, "zoom:Share": true])
        )
        t.apply(
            "zoom",
            value: ["zoom:Share"],
            reach: .listed(["Work"]),
            editing: "Work"
        )
        #expect(
            t.floatRuleOverride(for: "Work", original: own)
                == RuleListOverride(rules: ["zoom": nil, "zoom:Share": true])
        )
    }
}

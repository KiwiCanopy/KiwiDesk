import Foundation
import Testing

@testable import KiwiDeskCore

/// An equal value is the profile's own or the shared one, never both
/// (#4448).
@Suite("A value's ground: shared or the profile's own (#4448)")
struct RuleReachGroundTests {
    @Test("An equal value on the other ground is another rule")
    func groundTellsEqualValuesApart() {
        let t = RuleReachTable<SpaceID>.appRules(
            base: ["slack": 2],
            overrides: [
                ("Work", AppRuleOverride(rules: ["slack": 2])),
                ("Home", AppRuleOverride(rules: ["slack": 2])),
                ("Away", nil),
            ]
        )
        #expect(t.sharers(of: "slack", editing: "Work") == ["Work", "Home"])
        #expect(t.sharers(of: "slack", editing: "Away") == ["Away"])
        #expect(t.differing("slack", editing: "Work") == ["Away"])
        #expect(t.differing("slack", editing: "Away") == ["Work", "Home"])
    }

    /// The trash on an own row equal to the shared one: Away follows,
    /// so the shared rule is not Work's to take away.
    @Test("Removing an equal own value keeps the rule others follow")
    func removeEqualOwnKeepsTheBase() {
        var t = RuleReachTable<SpaceID>.appRules(
            base: ["slack": 2],
            overrides: [
                ("Work", AppRuleOverride(rules: ["slack": 2])),
                ("Away", nil),
            ]
        )
        t.apply(
            "slack",
            value: nil,
            reach: .listed(["Work"]),
            removal: .everywhere,
            editing: "Work"
        )
        #expect(t.resolved("slack", for: "Work") == nil)
        #expect(t.resolved("slack", for: "Away") == 2)
    }

    /// `slack` shared as 2, and removed from Work's page.
    private func removed(
        _ overrides: [(String, AppRuleOverride?)],
        _ removal: RuleRemoval = .everywhere
    ) -> RuleReachTable<SpaceID> {
        var t = RuleReachTable<SpaceID>.appRules(
            base: ["slack": 2],
            overrides: overrides
        )
        t.apply(
            "slack",
            value: nil,
            reach: .listed(["Work"]),
            removal: removal,
            editing: "Work"
        )
        return t
    }

    private func own(_ space: SpaceID?) -> AppRuleOverride {
        AppRuleOverride(rules: ["slack": space])
    }

    @Test("Removing the shared rule keeps an equal own one")
    func removeSharedKeepsEqualOwn() {
        let t = removed([("Work", nil), ("Home", own(2)), ("Away", own(nil))])
        #expect(t.base["slack"] == nil)
        #expect(t.resolved("slack", for: "Work") == nil)
        #expect(t.resolved("slack", for: "Home") == 2)
        // Away's mark has nothing left to leave out.
        #expect(t.ownKeys(of: "Away").isEmpty)
    }

    @Test("A value every profile owns takes the equal shared one with it")
    func removeOwnedByAllTakesTheBase() {
        let t = removed([("Work", own(2)), ("Home", own(2))])
        #expect(t.base["slack"] == nil)
        #expect(t.ownKeys(of: "Work").isEmpty)
        #expect(t.ownKeys(of: "Home").isEmpty)
    }

    /// Nobody follows, but the trash named Work alone.
    @Test("An own value leaves the shared one where another differs")
    func removeOwnBesideAnother() {
        let t = removed([("Work", own(2)), ("Home", own(3))])
        #expect(t.base["slack"] == 2)
        #expect(t.resolved("slack", for: "Work") == nil)
        #expect(t.resolved("slack", for: "Home") == 3)
    }

    @Test("Naming every profile takes the shared rule and the own ones")
    func namingAllTakesBothGrounds() {
        let t = removed(
            [("Work", nil), ("Home", own(2)), ("Away", own(3))],
            .from(["Work", "Home", "Away"])
        )
        #expect(t.base["slack"] == nil)
        #expect(t.resolved("slack", for: "Work") == nil)
        #expect(t.resolved("slack", for: "Home") == nil)
        #expect(t.resolved("slack", for: "Away") == nil)
    }

    /// The trash after an unsaved "All profiles" (#4590).
    @Test("A shared tick's removal spares the own values it did not join")
    func sharedTickRemovesTheBase() {
        for work in [nil, own(2), own(3)] {
            let t = removed(
                [
                    ("Work", work), ("Home", own(2)), ("Away", nil),
                    ("Desk", own(3)), ("Den", own(nil)),
                ],
                .shared(joining: ["Desk"])
            )
            #expect(t.base["slack"] == nil)
            for name in ["Work", "Away", "Desk", "Den"] {
                #expect(t.ownKeys(of: name).isEmpty, "\(name)")
            }
            #expect(t.resolved("slack", for: "Home") == 2)
        }
    }

    /// What was ticked was the page's own new rule.
    @Test(
        "A ticked removal leaves a rule the page left out",
        arguments: [RuleRemoval.shared(joining: []), .from(["Work", "Home"])]
    )
    func tickWithNothingStored(_ removal: RuleRemoval) {
        let t = removed([("Work", own(nil)), ("Home", nil)], removal)
        #expect(t.resolved("slack", for: "Home") == 2)
    }

    @Test("A profile that changed ground alone counts as changed")
    func groundCountsAsAChange() {
        let old = RuleReachTable<SpaceID>.appRules(
            base: ["slack": 2],
            overrides: [("Work", nil), ("Home", nil), ("Away", nil)]
        )
        var new = old
        new.apply(
            "slack",
            value: 2,
            reach: .listed(["Work", "Home"]),
            editing: "Work"
        )
        #expect(
            new.profilesChanged(from: old, keys: ["slack"])
                == ["Work", "Home"]
        )
    }
}

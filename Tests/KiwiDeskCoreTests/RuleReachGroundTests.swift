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
}

import Testing

@testable import KiwiDeskCore

/// A rule removed from the profiles named, in the table every family
/// shares (#4393).
@Suite("A rule removed from the profiles named (#4393)")
struct RuleReachRemoveFromTests {
    /// Travel, not named, keeps a shared rule and one of its own
    /// (#4393).
    @Test("Remove from a list takes the named holders alone")
    func removeFromAList() {
        var t = RuleReachTable<SpaceID>.appRules(
            base: ["slack": 2, "mail": 1],
            overrides: [
                ("Work", AppRuleOverride(rules: ["figma": 3])),
                ("Home", AppRuleOverride(rules: ["figma": 3, "mail": 4])),
                ("Travel", AppRuleOverride(rules: ["figma": 3])),
            ]
        )
        for key in ["slack", "figma", "mail"] {
            t.apply(
                key,
                value: nil,
                reach: .listed(["Work", "Home"]),
                removal: .from(["Work", "Home"]),
                editing: "Work"
            )
        }
        #expect(t.base == ["slack": 2, "mail": 1])
        #expect(t.resolved(for: "Work").isEmpty)
        #expect(t.entries["Work"]?["figma"] == nil)
        // Home's own value for Mail is another rule.
        #expect(t.resolved(for: "Home") == ["mail": 4])
        #expect(t.resolved("figma", for: "Travel") == 3)
        #expect(t.touched["Travel"] == nil)
    }
}

import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The keep half of `kiwidesk mcp` for app rules (#1685 ▸ Ruling
/// 6c): a rule change is told as going to the shared rules, and a
/// keep names every profile it reached.
@Suite("MCP keep rules")
struct MCPKeepRulesTests {
    @Test("a shared-rule keep is told and names the profiles reached")
    func sharedRulesAreTold() throws {
        let app = MCPKeepTests.FakeApp()
        app.touched["app_rule.set_space"] = [
            MCPKeepTests.leaf("/app_rules/com.x", .sharedRules),
            MCPKeepTests.leaf("/shared/focus_wrap", .sharedRules),
        ]
        let set = try MCPKeepTests.run(app, "app_rule.set_space")
        #expect(MCPKeepTests.text(set).contains("a shared value or rule"))
        app.keepAnswer = .object([
            "profile": .string("Work"),
            "kept": .array([
                .object([
                    "id": .string("/app_rules/com.x"),
                    "owner": .string("shared_rules"),
                ]),
                .object([
                    "id": .string("/shared/focus_wrap"),
                    "owner": .string("shared_rules"),
                ]),
            ]),
            "rule_profiles": .array([.string("Home"), .string("Work")]),
        ])
        let kept = try MCPKeepTests.call(app, MCPTools.keep)
        let text = MCPKeepTests.text(kept)
        #expect(text.contains("Kept 2 change(s) in the shared values."))
        #expect(text.contains("apply in: Home, Work"))
    }

    /// A rule the profile holds reaches every profile holding it; a
    /// value it holds stays there.
    @Test("only an own rule is told as reaching other profiles")
    func ownRuleIsTold() {
        for (id, isRule) in [
            ("/float_rules/com.x", true), ("/tile_rules/com.x", true),
            ("/focus_wrap", false), ("/gesture/default/tap5", false),
            ("/settings/gap/global", false),
        ] {
            let text = MCPWording.unkept(
                [MCPKeepTests.leaf(id, .profile)],
                profile: "Work"
            )
            #expect(
                text.contains("holding the same rule") == isRule,
                "\(id)"
            )
        }
    }

    @Test("an app-wide keep is told apart from the profile's")
    func appWideIsTold() {
        let wide = MCPKeepTests.leaf("/app_wide/refusal/sound", .appWide)
        let own = MCPKeepTests.leaf("/settings/border/width")
        #expect(
            MCPWording.unkept([wide], profile: "Work")
                .contains("an app-wide value into the settings")
        )
        #expect(
            !MCPWording.unkept([wide], profile: "Work")
                .contains("profile load")
        )
        #expect(
            !MCPWording.unkept([own], profile: "Work").contains("app-wide")
        )
        func kept(_ leaves: [TouchedLeaf]) -> String {
            MCPWording.kept(leaves, profile: "Work", followers: nil)
        }
        #expect(kept([wide]) == "Kept 1 change(s) in the app-wide settings.")
        #expect(
            kept([own, wide])
                == "Kept 2 change(s) in the profile \"Work\" and the "
                + "app-wide settings."
        )
    }

    @Test("run tells the model a shortcut saves at once")
    func runWarnsShortcutsSave() throws {
        let run = try #require(
            MCPTools.all.first { $0.name == MCPTools.run }
        )
        guard case .object(let tool) = run.definition else {
            Issue.record("no definition")
            return
        }
        let text = tool["description"]?.stringValue ?? ""
        #expect(text.contains(MCPWording.shortcutsSave))
    }

    @Test(
        "every tool that sends a command says the clipboard saves",
        arguments: [
            MCPTools.run, MCPTools.runBatch, MCPTools.runDestructive,
        ]
    )
    func clipboardSaves(name: String) throws {
        let found = try #require(MCPTools.all.first { $0.name == name })
        guard case .object(let tool) = found.definition else {
            Issue.record("no definition")
            return
        }
        let text = tool["description"]?.stringValue ?? ""
        #expect(text.contains(MCPWording.clipboardSaves))
    }

    @Test("the save warning names every shortcut verb that writes")
    func shortcutsSaveNamesEveryWriter() {
        let writers = APIReference.entries.filter {
            $0.group == "shortcut" && $0.command != nil
                && APIReference.kind(of: $0) != .query
        }
        #expect(!writers.isEmpty)
        for entry in writers {
            #expect(
                MCPWording.shortcutsSave.contains(entry.qualifiedName),
                "\(entry.qualifiedName) is missing from shortcutsSave"
            )
        }
    }
}

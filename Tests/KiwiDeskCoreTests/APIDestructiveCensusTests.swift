import Foundation
import Testing

@testable import KiwiDeskCore

/// The destructive register (#1685): `kiwidesk mcp` sends every
/// command it lists to the tool MCP clients confirm, and every
/// other command to the one they may run unasked. A command
/// missing from it is run without asking the user.
///
/// No guard can read whether a verb loses something, so the net
/// is the verb's NAME: a command whose last word starts with a
/// destructive verb is in the register or ruled out below. A
/// destructive verb named otherwise (`set_*` that drops a file)
/// is outside this net and is review's.
@Suite("destructive command register")
struct APIDestructiveCensusTests {
    /// Verb prefixes that read as losing something.
    static let destructiveVerbs = [
        "delete", "remove", "close", "reset", "clear", "reload",
        "load", "save", "import", "restore", "discard", "forget",
        "kill", "quit", "prepare_restart", "drop", "overwrite",
        "apply", "replace", "rename", "bind", "unbind", "hide",
    ]

    /// Commands whose name reads destructive and which lose
    /// nothing, each with its reason.
    static let ruledSafe: [String: String] = [
        "gesture.bind": "binds a gesture for the session; "
            + "another bind puts it back (#3199)",
        "gesture.unbind": "turns a gesture off for the session; "
            + "a bind puts it back (#3199)",
        "look.apply": "a live paint like a batch of setters: it "
            + "writes nothing, and a set or another apply puts the "
            + "values back (#1685)",
        "look.save": "refuses an existing or bundled name, so it "
            + "never replaces a look (#1685)",
        "look.rename": "refuses a taken name, and a second rename "
            + "puts the name back (#4361)",
        "look.import": "saves under a free name, so it replaces no "
            + "look (#4361)",
        "palette.apply": "a live paint like a batch of setters: it "
            + "writes nothing, and another apply puts the colors "
            + "back (#4361)",
        "palette.save": "refuses an existing or bundled name, so it "
            + "never replaces a palette (#4361)",
        "palette.rename": "refuses a taken name, and a second rename "
            + "puts the name back (#4361)",
        "layer.rename": "refuses a taken name, and a second rename "
            + "puts the name back (#4367)",
        "palette.import": "saves under a free name, so it replaces "
            + "no palette (#4361)",
        "app_rule.remove_space": "live only: a set puts the rule "
            + "back, and only a keep writes (#1685 ▸ Ruling 6c)",
        "app_rule.remove_float": "live only: a set puts the rule "
            + "back, and only a keep writes (#1685 ▸ Ruling 6c)",
        "kiwihub.remove_window_rule": "live only: a set puts the "
            + "rule back, and only a keep writes (#4526)",
        "app_rule.remove_tile": "live only: a set puts the rule "
            + "back, and only a keep writes (#4363)",
        "rename_profile": "refuses a taken name, and a second rename "
            + "puts the name back (#4360)",
        "rename_space": "refuses a taken name, and a second rename "
            + "puts the name back (#4362)",
        "rename_lineup": "refuses a taken name, and a second rename "
            + "puts the name back (#4362)",
        "kiwivision.rename_lens": "refuses a taken name, and a second "
            + "rename puts the name back (#4362)",
        "unbind_profile_from_desktop": "a session value that loads "
            + "nothing: a bind or a reload puts it back (#4360)",
        "kiwivision.delete_lens": "a session value: a reload or a "
            + "define_lens puts the lens back (#2103 ruling 40)",
        "delete_lineup": "a session value: a reload puts a stored "
            + "lineup back, and a Save keeps it (#3821 ruling 15)",
    ]

    @Test("every registered name is a command a caller can run")
    func membersAreCommands() {
        let runnable = Set(
            APIReference.entries.filter { $0.command != nil }
                .map(\.qualifiedName)
        )
        #expect(!APIReference.destructive.isEmpty)
        for name in APIReference.destructive {
            let message =
                "\(name) is in the destructive register but is "
                + "no command"
            #expect(runnable.contains(name), "\(message)")
        }
    }

    @Test("a verb named like a destructive one is ruled")
    func destructiveNamesAreRuled() {
        let runnable = APIReference.entries.filter {
            $0.command != nil
        }
        #expect(!runnable.isEmpty)
        for entry in runnable {
            let verb = entry.name
            guard
                Self.destructiveVerbs.contains(where: {
                    APIReference.firstWord(of: verb, is: $0)
                })
            else { continue }
            let name = entry.qualifiedName
            let message =
                "\(name) reads destructive: add it to "
                + "APIReference.destructive or rule it safe here"
            #expect(
                APIReference.destructive.contains(name)
                    || Self.ruledSafe[name] != nil,
                "\(message)"
            )
        }
    }

    @Test("ruled-safe entries name commands outside the register")
    func ruledSafeIsDisjoint() {
        for name in Self.ruledSafe.keys {
            #expect(!APIReference.destructive.contains(name))
            #expect(APIReference.entry(named: name) != nil)
        }
    }

    @Test("the listing carries the flag, by name and by alias")
    func listingCarriesTheFlag() throws {
        let response = APIReference.helpResponse(for: "delete_space")
        guard case .object(let entry)? = response.data else {
            Issue.record("expected an object payload")
            return
        }
        #expect(entry["destructive"] == .bool(true))
        let safe = APIReference.helpResponse(for: "focus")
        guard case .object(let other)? = safe.data else {
            Issue.record("expected an object payload")
            return
        }
        #expect(other["destructive"] == .bool(false))
        // A Lua spelling resolves to its command's entry, which is
        // what every reader of the flag asks.
        let alias = try #require(
            APIReference.entries.first {
                !$0.aliases.isEmpty && $0.command != nil
            }
        )
        for name in alias.aliases {
            #expect(
                APIReference.entry(named: name)?.qualifiedName
                    == alias.qualifiedName
            )
        }
    }
}

import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// `kiwidesk look-schema` (#3892): the KiwiDesk-Looks schema sync
/// (`scripts/schema_sync.py`) calls the verb by name, probes for
/// its usage line to tell a build that has it, and reads these keys
/// and rule spellings into `schema/keys.json`. Like
/// `CLIPreviewContractTests`, a change that reds here breaks a
/// reader outside this repository and moves that reader with it.
@Suite("Look schema contract")
struct LookSchemaContractTests {
    @Test("the verb and its usage line are fixed")
    func verb() {
        #expect(CLIRoute.of("look-schema") == .lookSchema)
        #expect(CLILookSchema.usage == "usage: kiwidesk look-schema")
        #expect(CLILookSchema.run(["kiwidesk", "look-schema", "--x"]) == 1)
    }

    /// `runCLI` sends the verb here, not to the socket, which needs
    /// a running instance the sync's runner never has.
    @Test("runCLI dispatches look-schema")
    func dispatches() {
        #expect(runCLI(["kiwidesk", "look-schema"]) == 0)
    }

    @Test("the document carries the keys the sync reads")
    func keys() throws {
        let json = try Self.document()
        #expect(
            Set(json.keys) == [
                "kiwidesk", "look_format", "style", "colors",
                "automatic_colors",
            ]
        )
        #expect(json["kiwidesk"] as? String == "9.9.9")
        #expect(json["look_format"] is Int)
        #expect(json["colors"] is [String])
        #expect(json["automatic_colors"] is [String])
    }

    /// Each kind spelled as `lookcheck.py`'s `check_value` reads it.
    @Test("every rule is spelled the way keys.json spells it")
    func spellings() throws {
        let style = try #require(
            Self.document()["style"] as? [String: [String: Any]]
        )
        #expect(!style.isEmpty)
        for (path, rule) in style {
            #expect(rule.count == 1, "\(path) has one kind")
            let (kind, value) = try #require(rule.first)
            switch kind {
            case "bool", "font", "gaps":
                #expect(value as? Bool == true, "\(path)")
            case "number":
                let ends = try #require(value as? [Any], "\(path)")
                #expect(ends.count == 2, "\(path)")
                for end in ends {
                    #expect(end is NSNull || end is NSNumber, "\(path)")
                }
            case "enum":
                let cases = try #require(value as? [String], "\(path)")
                #expect(!cases.isEmpty, "\(path)")
            default:
                Issue.record("\(path) has an unknown kind \(kind)")
            }
        }
    }

    private static func document() throws -> [String: Any] {
        let data = try LookSchema.json(version: "9.9.9")
        return try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
    }
}

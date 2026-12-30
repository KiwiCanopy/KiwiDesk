import Foundation
import KiwiDeskCore

/// Renders command response payloads for stdout.
enum CLIOutput {
    /// Encodes `data` with sorted keys (#1034), pretty-printed if requested.
    static func render(
        _ data: JSONValue,
        pretty: Bool
    ) -> String? {
        let encoder = JSONEncoder()
        // A path reads as typed: `/`, never `\/`.
        encoder.outputFormatting =
            pretty
            ? [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
            : [.sortedKeys, .withoutEscapingSlashes]
        guard let encoded = try? encoder.encode(data) else {
            return nil
        }
        return String(data: encoded, encoding: .utf8)
    }

    /// Whether stdout is connected to a terminal.
    static var stdoutIsTerminal: Bool {
        isatty(FileHandle.standardOutput.fileDescriptor) == 1
    }

    /// One human line per `declared_in` source a payload carries
    /// (#1509), for stderr — stdout stays the JSON a script
    /// parses. Empty for a payload without the key.
    static func declaredInNotes(_ data: JSONValue) -> [String] {
        guard case .object(let fields) = data,
            case .array(let sources)? = fields["declared_in"]
        else { return [] }
        return sources.compactMap(\.stringValue).map(note)
    }

    /// The line for a shared write the live profile's own value
    /// outranks (#4424), for stderr too.
    static func reachNote(_ data: JSONValue) -> String? {
        guard data["in_effect"] == .bool(false),
            let profile = data["profile"]?.stringValue
        else { return nil }
        return "note: changed the shared value; profile \"\(profile)\" "
            + "keeps its own, so nothing changes now"
    }

    private static func note(for source: String) -> String {
        let profile = "profile:"
        if source.hasPrefix(profile) {
            let name = source.dropFirst(profile.count)
            return "removed from the live layout but still in "
                + "saved profile \"\(name)\" — "
                + "delete it with scope profile to remove it there too"
        }
        let standard = "standard:"
        if source.hasPrefix(standard) {
            let name = source.dropFirst(standard.count)
            return "still composed by the built-in \"\(name)\" "
                + "standard — save a profile to make this durable"
        }
        switch source {
        case "init.lua":
            return "still created by init.lua — "
                + "remove the call that creates it"
        default:
            return "still declared in \(source)"
        }
    }
}

extension JSONValue {
    /// An object's member, or nil for any other value.
    subscript(_ key: String) -> JSONValue? {
        if case .object(let members) = self { return members[key] }
        return nil
    }

    /// A scalar as text — a number through `stringValue`'s
    /// whole-number rendering (#386), a boolean as `true`/`false`;
    /// nil for null, an object or an array.
    var scalarText: String? {
        if case .bool(let flag) = self { return flag ? "true" : "false" }
        return stringValue
    }
}

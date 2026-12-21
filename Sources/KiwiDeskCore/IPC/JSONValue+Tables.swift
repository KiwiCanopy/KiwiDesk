import Foundation

/// A command's table argument, whichever door it came through: an
/// object or array as Lua hands it, or the same table written as JSON
/// text, as the CLI, the socket and MCP pass every argument (#3998).
extension JSONValue {
    /// The table this value carries, or the JSON object its text
    /// spells; nil for anything else.
    public var objectValue: [String: JSONValue]? {
        if case .object(let table) = tableValue { return table }
        return nil
    }

    /// The list this value carries, or the JSON array its text
    /// spells; nil for anything else.
    public var arrayValue: [JSONValue]? {
        if case .array(let list) = tableValue { return list }
        return nil
    }

    /// Self for a table or list; for text opening with `{` or `[`,
    /// the JSON it parses as. Other text never parses, so `"800pt"`
    /// and `"1,2"` keep their own readings.
    private var tableValue: JSONValue? {
        guard case .string(let text) = self else { return self }
        let json = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = json.first, first == "{" || first == "[" else {
            return nil
        }
        return try? JSONDecoder().decode(
            JSONValue.self,
            from: Data(json.utf8)
        )
    }
}

import Foundation

/// `kiwidesk look-schema`'s output (#3892): the KiwiDesk-Looks sync
/// workflow merges it into `schema/keys.json`, so its keys and each
/// rule's spelling are that file's (`LookSchemaContractTests`).
extension LookSchema {
    /// The vocabulary as a JSON object, keys sorted. `version` names
    /// the build that printed it.
    public static func document(version: String) -> [String: Any] {
        let automatic = ColorPaletteKeys.all.filter {
            ColorPaletteKeys.allowsAutomatic($0)
        }
        return [
            "kiwidesk": version,
            "look_format": LookDocument.currentFormat,
            "style": rules.mapValues(\.json),
            "colors": ColorPaletteKeys.all,
            "automatic_colors": automatic,
        ]
    }

    /// `document(version:)` as pretty, key-sorted UTF-8 JSON.
    public static func json(version: String) throws -> Data {
        try JSONSerialization.data(
            withJSONObject: document(version: version),
            options: [.prettyPrinted, .sortedKeys]
        )
    }
}

extension LookSchema.Rule {
    /// The rule as `keys.json` spells it: `{"bool": true}`,
    /// `{"number": [min, max]}` with null for an open end,
    /// `{"enum": [...]}`, `{"font": true}` or `{"gaps": true}`.
    var json: [String: Any] {
        switch self {
        case .bool: return ["bool": true]
        case .number(let low, let high):
            let ends: [Any] = [low ?? NSNull(), high ?? NSNull()]
            return ["number": ends]
        case .choice(let cases): return ["enum": cases]
        case .font: return ["font": true]
        case .gaps: return ["gaps": true]
        }
    }
}

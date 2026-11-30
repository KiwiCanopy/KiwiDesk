import KiwiDeskCore

/// The one English line a setter's reply carries where the value it
/// stored has no effect, or plays as another (#3066): the CLI prints
/// it to stderr and `kiwidesk mcp` appends it to its text. English,
/// as every CLI/IPC string is; Settings narrates the same
/// `SettingEffect` in its own catalog words.
enum SetterNote {
    /// One line per touched leaf that carries an effect, in the
    /// report's order.
    static func lines(_ report: ChangeReport?) -> [String] {
        report?.touched.compactMap(line(for:)) ?? []
    }

    /// The note for one leaf, nil where it takes effect as named.
    static func line(for leaf: TouchedLeaf) -> String? {
        guard let effect = leaf.effect else { return nil }
        let stored = leaf.value.map(text(of:)) ?? "this value"
        let verdict =
            effect.playsAs.map { "plays as \(text(of: $0))" }
            ?? "has no effect"
        return "note: \(leaf.id): \(stored) \(verdict): "
            + cause(of: effect.reason) + "."
    }

    /// Why, for every reason Core can name.
    static func cause(of reason: SettingEffect.Reason) -> String {
        switch reason {
        case .besideAlwaysBar:
            return "a bar set to always shares its edge "
                + "on some screen or in some layout"
        case .barOnPocketEdge:
            return "a bar shown at rest shares its edge on some "
                + "screen or in some layout, so the pocket rests "
                + "as a section of it"
        case .noPlate:
            return "a boxed background draws no plate to grow from"
        case .noBarHides:
            return "no bar ever hides, so there is nothing to reveal"
        }
    }

    private static func text(of value: JSONValue) -> String {
        value.stringValue ?? MCPTools.text(of: value)
    }
}

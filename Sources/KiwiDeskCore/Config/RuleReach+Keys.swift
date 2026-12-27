import Foundation

// How a shortcut row is named by what it runs: a key is one action in
// one layer, a value its chord — or a key sequence, keyed by its
// leader, its value the tree (#3124, `RuleReach+KeySequences`). Which
// row an edit is made on is told by its id (`KeyRowTable`, #4312).

extension RuleReachTable where Value == String {
    /// The key of `lua` in `layer`.
    public static func keyID(layer: String, lua: String) -> String {
        layer + "\u{1F}" + lua
    }

    /// The layer and action a key names.
    public static func keyParts(_ key: String) -> (layer: String, lua: String)
    {
        let parts = key.split(
            separator: "\u{1F}",
            maxSplits: 1,
            omittingEmptySubsequences: false
        )
        return (String(parts[0]), parts.count > 1 ? String(parts[1]) : "")
    }

    /// Each key's value per layer — the first row where an action
    /// is bound twice, or a leader opens two sequences.
    public static func combos(_ layers: [KeyLayer]) -> [String: String] {
        var result: [String: String] = [:]
        for layer in layers {
            for (key, row) in keyedRows(layer) where result[key] == nil {
                result[key] = value(of: row)
            }
        }
        return result
    }

    /// Whether two layer lists carry the same shortcuts — names,
    /// icons and each row's combo and action, in order. Label and
    /// kind are presentation the import classifier rewrites.
    public static func sameShortcuts(_ a: [KeyLayer], _ b: [KeyLayer]) -> Bool
    {
        func shape(_ layers: [KeyLayer]) -> [[String]] {
            layers.map { layer in
                [layer.name, layer.icon ?? ""]
                    // What a row says of itself is stored too
                    // (#2544): a changed description is a write.
                    // A sequence's whole tree is its row (#1871).
                    + layer.bindings.map(\.shortcutShape)
            }
        }
        return shape(a) == shape(b)
    }
}

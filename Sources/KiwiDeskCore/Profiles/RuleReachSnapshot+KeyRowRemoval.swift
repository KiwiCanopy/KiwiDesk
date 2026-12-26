import Foundation

/// One shortcut row taken out of the files (#4312). The key table
/// files one chord per action, so a removal told by the action takes
/// or keeps the wrong one where it has two; this one is told by the
/// chord, and laid over the files ahead of the row encode.
extension RuleReachSnapshot {
    /// Removes `key`'s row on `value`: from `editing` alone, or from
    /// the base and every profile that holds it as its filed or shared
    /// one. Another profile's own further row stays.
    public mutating func removeKeyRow(
        _ key: String,
        value: String,
        removal: RuleRemoval,
        editing: String
    ) throws {
        typealias Table = RuleReachTable<String>
        func isRow(_ row: KeyBinding, _ layer: KeyLayer) -> Bool {
            Table.key(of: row, layer: layer.name) == key
                && Table.value(of: row) == value
        }
        func holds(_ layers: [KeyLayer]) -> Bool {
            layers.contains { layer in
                layer.bindings.contains { isRow($0, layer) }
            }
        }
        let drop: ([KeyLayer]) -> [KeyLayer] = { layers in
            layers.map { layer in
                var left = layer
                left.bindings.removeAll { isRow($0, layer) }
                return left
            }
        }
        guard removal == .everywhere else {
            return try rewriteLayers([editing: drop])
        }
        let shared = storedKeyBase.first { holds([$0]) }?.name
        let reached = keyLayers.profiles.filter { profile in
            if profile == editing { return true }
            if keyLayers.extras[profile]?[key]?.contains(value) == true {
                return false
            }
            // A left-out mark goes with the row it left out.
            let marks = shared.flatMap {
                storedKeyOverrides[profile]?.removed[$0]
            }
            return holds(storedKeyLayers(for: profile))
                || marks?.contains(value) == true
        }
        try rewriteLayers(
            Dictionary(uniqueKeysWithValues: reached.map { ($0, drop) }),
            base: shared == nil ? nil : drop
        )
    }

    /// How far a removal of `key`'s row on `value` from `page` goes
    /// unasked: a profile's own further key is its alone.
    func defaultRemoval(_ key: String, value: String, page: String)
        -> RuleRemoval
    {
        let isOwn = keyLayers.extras[page]?[key]?.contains(value) == true
        return isOwn && !keyLayers.baseValues(key).contains(value)
            ? .here : .everywhere
    }
}

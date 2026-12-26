import Foundation

/// The edited page's rows told apart for the key table (#4302): the
/// value it files per action, and the profile's further ones.
extension RuleReachSnapshot {
    /// Each key's value as `page` holds it, for the encode: the row
    /// the files' own value stands for, never a further one, which
    /// `extras` lists. Where the shared row is gone and a further one
    /// has a reach `picked`, the pick is that row's: the shared one
    /// leaves by its `removal` first, and the row is filed instead.
    public mutating func readPage(
        _ page: [KeyLayer],
        opened: [UUID: KeyBinding],
        editing: String,
        picked: Set<String>,
        removal: [String: RuleRemoval]
    ) -> [String: String] {
        typealias Table = RuleReachTable<String>
        let storedPage = Table.allCombos(storedKeyLayers(for: editing))
        let storedBase = Table.allCombos(storedKeyBase)
        var filed: [String: String] = [:]
        var further: [String: [String]] = [:]
        for (key, rows) in Table.pageRows(page, opened: opened) {
            let split = KeyRowSplit(
                page: rows,
                storedPage: storedPage[key] ?? [],
                storedBase: storedBase[key] ?? []
            )
            var own = split.own
            if let entry = split.entry {
                filed[key] = entry
                if let at = own.firstIndex(of: entry) { own.remove(at: at) }
            } else if picked.contains(key), let first = own.first {
                keyLayers.applyKey(
                    key,
                    value: nil,
                    reach: .shared(joining: []),
                    removal: removal[key] ?? .everywhere,
                    editing: editing
                )
                promotedKeys.insert(key)
                filed[key] = first
                own.removeFirst()
            }
            if !own.isEmpty { further[key] = own }
        }
        keyLayers.extras[editing] = further.isEmpty ? nil : further
        return filed
    }
}

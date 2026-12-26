import Foundation

/// The edited page's rows told apart for the key table (#4302): the
/// value it files per action, and the profile's further ones.
extension RuleReachSnapshot {
    /// Each key's value as `page` holds it, for the encode: the row
    /// the files' own value stands for, never a further one, which
    /// `extras` lists. A further row in `picked` was given a reach of
    /// its own once the shared one was gone: that one leaves by its
    /// `removal` first, and the further row is filed instead.
    public mutating func readPage(
        _ page: [KeyLayer],
        opened: [UUID: KeyBinding],
        editing: String,
        picked: [String: UUID],
        removal: [String: RuleRemoval]
    ) -> [String: String] {
        typealias Table = RuleReachTable<String>
        let storedPage = Table.allCombos(storedKeyLayers(for: editing))
        let storedBase = Table.allCombos(storedKeyBase)
        var filed: [String: String] = [:]
        var further: [String: [String]] = [:]
        for (key, rows) in Table.pageRows(page, opened: opened) {
            let shared = storedBase[key] ?? []
            let holdsShared = rows.contains {
                $0.was.map(shared.contains) ?? false
            }
            let mine =
                holdsShared
                ? nil
                : rows.first { $0.id != nil && $0.id == picked[key] }
            let split = KeyRowSplit(
                page: rows.filter { mine == nil || $0.id != mine?.id },
                storedPage: storedPage[key] ?? [],
                storedBase: shared
            )
            var own = split.own
            if let mine {
                keyLayers.applyKey(
                    key,
                    value: nil,
                    reach: .shared(joining: []),
                    removal: removal[key] ?? .everywhere,
                    editing: editing
                )
                promotedKeys.insert(key)
                filed[key] = mine.value
                own = split.shared + own
            } else if let entry = split.entry {
                filed[key] = entry
                if let at = own.firstIndex(of: entry) { own.remove(at: at) }
            }
            if !own.isEmpty { further[key] = own }
        }
        keyLayers.extras[editing] = further.isEmpty ? nil : further
        return filed
    }
}

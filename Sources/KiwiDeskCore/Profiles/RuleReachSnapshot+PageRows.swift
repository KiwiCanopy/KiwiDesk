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
        var alsoShared: [String: [String]] = [:]
        let before = keyLayers
        let paged = Table.pageRows(
            page,
            opened: opened,
            storedPage: storedPage,
            storedBase: storedBase
        )
        for (key, rows) in paged {
            let inBase = storedBase[key] ?? []
            let holdsShared = rows.contains {
                $0.was.map(inBase.contains) ?? false
            }
            let mine =
                holdsShared
                ? nil
                : rows.first { $0.id != nil && $0.id == picked[key] }
            let split = KeyRowSplit(
                page: rows.filter { mine == nil || $0.id != mine?.id },
                storedPage: storedPage[key] ?? [],
                storedBase: inBase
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
                if split.shared.isEmpty, storedPage[key] == nil,
                    let was = rows.first(where: { $0.value == entry })?
                        .ownBefore
                {
                    carriedReach[key] =
                        before.resolved(was.key, for: editing) == was.value
                        ? before.reach(of: was.key, editing: editing)
                        : .listed([editing])
                }
            }
            let shared = split.shared.filter { $0 != filed[key] }
            if !shared.isEmpty { alsoShared[key] = shared }
            if !own.isEmpty { further[key] = own }
        }
        keyLayers.extras[editing] = further.isEmpty ? nil : further
        keyLayers.sharedExtras[editing] = alsoShared
        return filed
    }
}

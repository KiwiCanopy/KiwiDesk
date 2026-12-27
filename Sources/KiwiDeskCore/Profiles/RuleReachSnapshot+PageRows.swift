import Foundation

/// A page's shortcuts as `readPage` reads them.
public struct KeyPageValues: Equatable, Sendable {
    /// The value the key table files per action.
    public var filed: [String: String] = [:]
    /// The shared keys past the filed one that the page changed.
    public var moves: [SharedKeyMove] = []
}

/// The edited page's rows told apart for the key table (#4302): the
/// value it files per action, and the profile's further ones.
extension RuleReachSnapshot {
    /// Whether the page's filed row of `key` is the profile's own: one
    /// picked in place of a shared key that went (#4302), or one moved
    /// here from another action (#4312).
    public func filesOwnRow(_ key: String) -> Bool {
        promotedKeys.contains(key) || carriedReach[key] != nil
    }

    /// Each key's value as `page` holds it, for the encode: the row
    /// the files' own value stands for, never a further one, which
    /// `extras` lists. A further row in `picked` was given a reach of
    /// its own once the shared one was gone: that one leaves by its
    /// `removal` first, and the further row is filed instead. A shared
    /// key past the filed one that changed is in `moves`; `isLoaded`
    /// says whether a key added here is shared.
    public mutating func readPage(
        _ page: [KeyLayer],
        opened: [UUID: KeyBinding],
        editing: String,
        isLoaded: Bool,
        picked: [String: UUID],
        removal: [String: RuleRemoval]
    ) -> KeyPageValues {
        typealias Table = RuleReachTable<String>
        let storedPage = Table.allCombos(storedKeyLayers(for: editing))
        let storedBase = Table.allCombos(storedKeyBase)
        var filed: [String: String] = [:]
        var moves: [SharedKeyMove] = []
        var further: [String: [String]] = [:]
        var alsoShared: [String: [String]] = [:]
        let before = keyLayers
        let paged = Table.pageRows(
            page,
            opened: opened,
            storedPage: storedPage,
            storedBase: storedBase
        )
        for (key, held) in paged {
            let inBase = storedBase[key] ?? []
            var rows = held
            // A row added after the trash took the profile's own key
            // from it alone is no change of that key (#4312).
            if inBase.isEmpty, removal[key] == .here {
                for at in rows.indices where rows[at].was == nil {
                    rows[at].ownBefore =
                        rows[at].ownBefore
                        ?? KeyPageOrigin(key: key, value: rows[at].value)
                }
            }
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
            var shared = split.sharedRows
            if mine == nil, inBase.count > 1,
                storedPage[key]?.contains(inBase[0]) == true,
                shared.contains(where: { $0.was != nil }),
                !shared.contains(where: { $0.was == inBase[0] })
            {
                // The filed one left the page: the next is filed, and a
                // profile that left that one out keeps out of it.
                keyLayers.giveUpShared(key) { $0 == inBase[0] }
            }
            if !isLoaded, storedPage[key]?.isEmpty == false {
                // One added on a stored page is that profile's alone.
                own += shared.filter { $0.was == nil }.map(\.value)
                shared.removeAll { $0.was == nil }
            }
            if mine == nil, let first = keyLayers.base[key] {
                for row in shared
                where row.was != first && row.was != row.value {
                    moves.append(
                        SharedKeyMove(key: key, old: row.was, value: row.value)
                    )
                    // This profile leaves the filed one out: the move
                    // is its write.
                    if filed[key] == row.value, row.was != nil {
                        filed[key] = row.was
                    }
                }
            }
            let alsoHeld = shared.map(\.value).filter { $0 != filed[key] }
            if !alsoHeld.isEmpty { alsoShared[key] = alsoHeld }
            if !own.isEmpty { further[key] = own }
        }
        keyLayers.extras[editing] = further.isEmpty ? nil : further
        keyLayers.sharedExtras[editing] = alsoShared
        moves.sort { ($0.key, $0.value) < ($1.key, $1.value) }
        return KeyPageValues(filed: filed, moves: moves)
    }
}

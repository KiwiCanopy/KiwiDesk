import Foundation

/// A lineup list's readers and writers (#3821): a profile's, the
/// session's or a Settings draft's.
extension Array where Element == Lineup {
    /// The lineup named `name`, exactly (ruling 4).
    public func named(_ name: String) -> Lineup? {
        first { $0.name == name }
    }

    /// Each lineup's icon by name; one with none is absent.
    public var icons: [String: String] {
        reduce(into: [:]) { $0[$1.name] = $1.icon }
    }

    /// The first name two lineups share, nil where none does.
    public var duplicateName: String? {
        var seen: Set<String> = []
        for lineup in self where !seen.insert(lineup.name).inserted {
            return lineup.name
        }
        return nil
    }

    /// Every lineup's cell of `from` names `to` (ruling 4).
    public mutating func renameSpace(from: SpaceID, to: SpaceID) {
        for index in indices { self[index].renameSpace(from: from, to: to) }
    }

    /// Every lineup's cell of `space` leaves (ruling 4).
    public mutating func removeSpace(_ space: SpaceID) {
        for index in indices { self[index].removeSpace(space) }
    }

    /// Every lineup at the remap's count takes the merge (ruling 17).
    public mutating func apply(_ remap: ScreenAreaRemap) {
        for index in indices { self[index].apply(remap) }
    }

    /// Drops the lineups filed under a forgotten screen count
    /// (ruling 4).
    public mutating func forget(count: Int) {
        removeAll { $0.count == count }
    }

    /// This draft list laid over `live` (#3821): each lineup through
    /// `Lineup.rebased`, so a merge or a deletion since the draft
    /// opened stands in every part the draft left alone. One live
    /// dropped goes unless the draft edited it, and one only live
    /// holds stays. `renamed` pairs a stored name with the draft's.
    public func rebased(
        from base: [Lineup],
        onto live: [Lineup],
        renamed: [String: String] = [:]
    ) -> [Lineup] {
        var list = compactMap { lineup -> Lineup? in
            guard let stored = storedName(of: lineup.name, renamed),
                let was = base.named(stored)
            else { return lineup }
            guard let now = live.named(stored) else {
                return lineup == was ? nil : lineup
            }
            return lineup.rebased(from: was, onto: now)
        }
        for lineup in live
        where base.named(lineup.name) == nil
            && list.named(lineup.name) == nil
        {
            list.append(lineup)
        }
        return list
    }

    /// The stored name of the draft lineup `name`, by the renames'
    /// log; nil for a new lineup under a name another left.
    public func storedName(
        of name: String,
        _ renamed: [String: String]
    ) -> String? {
        renamed.first { $0.value == name }?.key
            ?? (renamed[name] == nil ? name : nil)
    }
}

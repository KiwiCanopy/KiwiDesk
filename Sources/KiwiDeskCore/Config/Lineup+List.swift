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

    /// The lineups of this list that are `old`'s under another name
    /// (new name → old name): one gone and one added with the same
    /// parts, else at the same place. A draft stores no rename, so
    /// its diff and its revert both read it here.
    public func renames(since old: [Lineup]) -> [String: String] {
        typealias Entry = EnumeratedSequence<[Lineup]>.Element
        var gone = old.enumerated().filter { named($0.element.name) == nil }
        let added = enumerated().filter { old.named($0.element.name) == nil }
        var renames: [String: String] = [:]
        func pair(_ matches: (Entry, Entry) -> Bool) {
            for new in added where renames[new.element.name] == nil {
                guard let at = gone.firstIndex(where: { matches($0, new) })
                else { continue }
                renames[new.element.name] = gone.remove(at: at).element.name
            }
        }
        pair { was, new in
            var moved = was.element
            moved.name = new.element.name
            return moved == new.element
        }
        pair { was, new in
            was.offset == new.offset && was.element.count == new.element.count
        }
        return renames
    }

    /// This draft list laid over `live` (#3821): a lineup the draft
    /// left as `base` held it takes live's copy, or goes where live
    /// dropped it, so a delete or a merge since the draft opened
    /// stands; an edited or added one stays the draft's, and one only
    /// live holds stays.
    public func rebased(from base: [Lineup], onto live: [Lineup]) -> [Lineup] {
        var list = compactMap { lineup in
            base.named(lineup.name) == lineup
                ? live.named(lineup.name) : lineup
        }
        for lineup in live
        where base.named(lineup.name) == nil
            && list.named(lineup.name) == nil
        {
            list.append(lineup)
        }
        return list
    }
}

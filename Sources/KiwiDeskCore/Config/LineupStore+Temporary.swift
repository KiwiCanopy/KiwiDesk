import Foundation

/// The temporary lineups (#4234): only these lose a cell with its
/// Space's drop and follow a held Space's number, since a stored or
/// declared cell names the profile's own Space.
extension LineupStore {
    /// Whether `new_lineup` made the lineup named `name`.
    public func isTemporary(_ name: String) -> Bool {
        temporary.named(name) != nil
    }

    /// Replaces the stored list. A temporary lineup whose name it
    /// brings takes the next free one, `naming` its number.
    mutating func install(
        stored list: [Lineup],
        naming: (Int) -> String
    ) {
        stored = list
        let taken = Set((stored + defined).map(\.name))
        for lineup in temporary where taken.contains(lineup.name) {
            let name = freeTemporaryName(naming)
            rewriteTemporary { list in
                for index in list.indices
                where list[index].name == lineup.name {
                    list[index].name = name
                }
            }
        }
    }

    /// The first name `naming` gives that no lineup has, a deleted
    /// one included, since a reload brings that back.
    func freeTemporaryName(_ naming: (Int) -> String) -> String {
        let taken = Set((stored + defined + temporary).map(\.name))
        var number = 1
        while taken.contains(naming(number)) { number += 1 }
        return naming(number)
    }

    /// Adds a lineup under a name `freeTemporaryName` gave; one with
    /// no cell is none.
    mutating func addTemporary(_ lineup: Lineup) {
        rewriteTemporary { $0.append(lineup) }
    }

    /// The temporary lineup named `name` becomes `kept`, stored.
    mutating func keepTemporary(_ name: String, as kept: Lineup) {
        rewriteTemporary { $0.removeAll { $0.name == name } }
        if stored.named(kept.name) == nil { stored.append(kept) }
    }

    /// Drops the cells naming `spaces`, which are gone or another
    /// arrangement's now.
    mutating func dropTemporaryCells(of spaces: some Sequence<SpaceID>) {
        rewriteTemporary { list in
            for space in spaces { list.removeSpace(space) }
        }
    }

    /// A held Space's new number.
    mutating func rekeyTemporaryCells(_ from: SpaceID, to: SpaceID) {
        rewriteTemporary { list in
            for index in list.indices {
                list[index].renameSpace(from: from, to: to)
            }
        }
    }
}

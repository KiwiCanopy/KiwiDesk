import Foundation

/// A temporary lineup's new name, for the trail to follow.
struct LineupRename: Equatable, Sendable {
    let from: String
    let to: String
}

/// The temporary lineups (#4234): only these lose a cell with its
/// Space's drop and follow a held Space's number and any Space's
/// area, since a stored or declared cell names the profile's own.
extension LineupStore {
    /// Whether `new_lineup` made the lineup named `name`.
    public func isTemporary(_ name: String) -> Bool {
        temporary.named(name) != nil
    }

    /// Replaces the stored list, and answers what `yieldNames` does.
    @discardableResult
    mutating func install(
        stored list: [Lineup],
        naming: (Int) -> String
    ) -> [LineupRename] {
        stored = list
        return yieldNames(naming)
    }

    /// `define_lineup`'s declaration, answering as `install` does.
    @discardableResult
    mutating func declare(
        _ lineup: Lineup,
        naming: (Int) -> String
    ) -> [LineupRename] {
        define(lineup)
        return yieldNames(naming)
    }

    /// A temporary lineup of a stored or declared one's name takes
    /// the next free one, `naming` its number; each rename made.
    private mutating func yieldNames(
        _ naming: (Int) -> String
    ) -> [LineupRename] {
        var renames: [LineupRename] = []
        let taken = Set((stored + defined).map(\.name))
        for lineup in temporary where taken.contains(lineup.name) {
            let name = freeTemporaryName(naming)
            rewriteTemporary { list in
                for index in list.indices
                where list[index].name == lineup.name {
                    list[index].name = name
                }
            }
            renames.append(LineupRename(from: lineup.name, to: name))
        }
        return renames
    }

    /// Whether a temporary lineup may take `name`: no lineup has it,
    /// a deleted one included, since a reload brings that back.
    func isFree(_ name: String) -> Bool {
        (stored + defined + temporary).named(name) == nil
    }

    /// The first free name `naming` gives.
    func freeTemporaryName(_ naming: (Int) -> String) -> String {
        var number = 1
        while !isFree(naming(number)) { number += 1 }
        return naming(number)
    }

    /// Adds a lineup under a name `freeTemporaryName` gave; one with
    /// no cell is none.
    mutating func addTemporary(_ lineup: Lineup) {
        rewriteTemporary { $0.append(lineup) }
    }

    /// The temporary lineup named `name` becomes `kept`, stored.
    mutating func keepTemporary(
        _ name: String,
        as kept: Lineup
    ) -> LineupRename {
        rewriteTemporary { $0.removeAll { $0.name == name } }
        if stored.named(kept.name) == nil { stored.append(kept) }
        return LineupRename(from: name, to: kept.name)
    }

    /// Every cell at `count` screens follows its Space to the slot
    /// `live` gives, as a renumber, a merge or a move leaves it.
    mutating func followSpaces(
        count: Int,
        _ live: (SpaceID) -> ScreenSlotKey?
    ) {
        rewriteTemporary { list in
            for index in list.indices where list[index].count == count {
                list[index].followSpaces(live)
            }
        }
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

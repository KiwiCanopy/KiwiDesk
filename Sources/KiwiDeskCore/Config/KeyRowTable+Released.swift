import Foundation

/// The rows whose key only this page gave up (`KeyPageDraft.released`,
/// #4382).
extension KeyPageEdit {
    /// A released row nothing is picked for is this page's alone,
    /// whatever chord it has now, unless the row that took its chord
    /// reaches everyone it did: one shared row holds a chord. One row
    /// kept here can release the next, so this runs until none is.
    mutating func settleReleased() {
        let alone = RuleReach.listed([editing])
        var isSettled = false
        while !isSettled {
            isSettled = true
            for at in link.rows.indices {
                let id = link.rows[at].row.id
                guard page.picks[id] == nil,
                    reach.rows[id]?.written != alone, isReleased(at)
                else { continue }
                reach.rows[id] = KeyPageReach.Row(
                    standard: alone,
                    written: alone
                )
                isSettled = false
            }
        }
    }

    private func isReleased(_ at: Int) -> Bool {
        let linked = link.rows[at]
        guard let was = linked.ref.flatMap(before.row) else {
            // A Built-in row leaves the page with its key; its next key
            // is a row of its own.
            return link.gone.contains {
                isReleased($0) && $0.row.sharesAction(with: linked.asked)
            }
        }
        return page.released.contains(linked.row.id)
            && !was.runsAs(linked.row)
            && !isTaken(
                was,
                from: reach.rows[linked.row.id]?.written,
                besides: linked.row.id
            )
    }

    /// Whether a row that left the page did so here alone.
    func isReleased(_ gone: KeyPageLink.Gone) -> Bool {
        guard let id = gone.openedID, page.released.contains(id),
            removal(of: gone) == nil
        else { return false }
        let had: RuleReach =
            gone.sharedID == nil
            ? .listed(holders(of: gone.row)) : .shared(joining: [])
        return !isTaken(gone.row, from: had)
    }

    /// The profiles that own `row` together, the page's among them.
    private func holders(of row: KeyRow) -> Set<String> {
        Set(before.twins(of: row, in: editing).keys).union([editing])
    }

    /// Whom a new row is for that stands for an own one Replace took off
    /// the page: each profile that had it, since the taking row can take
    /// the key from all of them (#4395). `settleReleased` keeps it here
    /// where it did not.
    func holdersOfReplaced(_ linked: KeyPageLink.Row) -> Set<String>? {
        link.gone.first { gone in
            gone.sharedID == nil && removal(of: gone) == nil
                && gone.openedID.map(page.released.contains) == true
                && gone.row.sharesAction(with: linked.asked)
        }.map { holders(of: $0.row) }
    }

    /// Whether a row of the page has the chord of `was` in every
    /// profile `reached` names. The chord, not its spelling; a row of
    /// the same action takes nothing away.
    private func isTaken(
        _ was: KeyRow,
        from reached: RuleReach?,
        besides id: UUID? = nil
    ) -> Bool {
        return link.rows.contains { taker in
            guard taker.row.id != id, !Self.isSame(taker.asked, was),
                taker.row.sharesChord(with: was)
            else { return false }
            switch (reach.rows[taker.row.id]?.written, reached) {
            case (.shared, _): return true
            case (.listed(let takers), .listed(let members)):
                return members.isSubset(of: takers)
            default: return false
            }
        }
    }

    /// Whether two rows do one thing, on whatever chord. Two sequences
    /// share a key by their leader alone, so they compare whole.
    static func isSame(_ row: KeyRow, _ other: KeyRow) -> Bool {
        guard row.binding.isSequence || other.binding.isSequence else {
            return row.sharesAction(with: other)
        }
        var other = other
        other.binding.combo = row.binding.combo
        return row.runsAs(other)
    }
}

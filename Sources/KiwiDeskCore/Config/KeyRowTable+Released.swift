import Foundation

/// The rows whose key only this page gave up (`KeyPageDraft.released`,
/// #4382), and the shared rows an edit takes a chord from unseen.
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
                isReleased($0) && $0.row.sharesAction(with: linked.row)
            }
        }
        return page.released.contains(linked.row.id)
            && !was.runsAs(linked.row)
            && !isTaken(was, from: reach.rows[linked.row.id]?.written)
    }

    /// Whether a row that left the page did so here alone.
    func isReleased(_ gone: KeyPageLink.Gone) -> Bool {
        guard let id = gone.openedID, page.released.contains(id),
            removal(of: gone) == nil
        else { return false }
        return !isTaken(gone.row, from: .shared(joining: []))
    }

    /// Whether a row of the page has the chord of `was` in every
    /// profile `reached` names. The chord, not its spelling.
    private func isTaken(_ was: KeyRow, from reached: RuleReach?) -> Bool {
        guard !was.binding.combo.isEmpty else { return false }
        return link.rows.contains { taker in
            guard taker.row.layer == was.layer,
                KeyCombo.equivalent(
                    taker.row.binding.combo,
                    was.binding.combo
                )
            else { return false }
            switch (reach.rows[taker.row.id]?.written, reached) {
            case (.shared, _): return true
            case (.listed(let takers), .listed(let members)):
                return members.isSubset(of: takers)
            default: return false
            }
        }
    }

    /// Names `row` on the page row written as `winner`, where the page
    /// left it out and so never drew it.
    mutating func noteEvicted(_ row: KeyRow, by winner: KeyRow) {
        guard !row.sharesAction(with: winner),
            !before.rows(for: editing).contains(where: { $0.id == row.id }),
            let at = written.first(where: { $0.value == winner.id })?.key
        else { return }
        let losers = before.profiles.filter { profile in
            before.rows(for: profile).contains { $0.id == row.id }
        }
        guard !losers.isEmpty else { return }
        reach.rows[link.rows[at].row.id]?.evicted = KeyPageReach.Evicted(
            row: row,
            profiles: Set(losers)
        )
    }
}

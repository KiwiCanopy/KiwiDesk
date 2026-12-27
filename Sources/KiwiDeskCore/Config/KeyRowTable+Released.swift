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
    /// profile `reached` names. The chord, not its spelling; a row of
    /// the same action takes nothing away.
    private func isTaken(_ was: KeyRow, from reached: RuleReach?) -> Bool {
        guard !was.binding.combo.isEmpty else { return false }
        return link.rows.contains { taker in
            guard taker.row.layer == was.layer,
                !taker.row.sharesAction(with: was),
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

    /// Names, on the shared row that took its chord, each row other
    /// profiles lose by it unasked: one this page alone gave up, or a
    /// shared one it leaves out and so never drew.
    mutating func noteEvicted() {
        let drawn = Set(
            link.rows.compactMap(\.sharedID) + link.gone.compactMap(\.sharedID)
        )
        let given =
            link.rows.filter { page.released.contains($0.row.id) }
            .compactMap { $0.ref.flatMap(before.row) }
            + link.gone.filter { gone in
                removal(of: gone) == .here
                    || gone.openedID.map(page.released.contains) == true
            }.map(\.row)
        for was in given + before.shared.filter({ !drawn.contains($0.id) })
        where !was.binding.combo.isEmpty {
            guard
                let taker = link.rows.indices.first(where: { at in
                    let row = link.rows[at].row
                    return isShared(at) && row.layer == was.layer
                        && !row.sharesAction(with: was)
                        && KeyCombo.equivalent(
                            row.binding.combo,
                            was.binding.combo
                        )
                })
            else { continue }
            let losers = before.profiles.filter { profile in
                profile != editing
                    && before.rows(for: profile).contains {
                        $0.sharesAction(with: was) && $0.sharesChord(with: was)
                    }
                    && !table.rows(for: profile).contains {
                        $0.sharesAction(with: was)
                            && !$0.binding.combo.isEmpty
                    }
            }
            guard !losers.isEmpty else { continue }
            reach.rows[link.rows[taker].row.id]?.evicted =
                KeyPageReach.Evicted(row: was, profiles: Set(losers))
        }
    }
}

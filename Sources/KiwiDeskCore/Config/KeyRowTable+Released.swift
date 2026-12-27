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
                !Self.isSame(taker.row, was),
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

    /// Whether two rows do one thing, on whatever chord. Two sequences
    /// share a key by their leader alone, so they compare whole.
    private static func isSame(_ row: KeyRow, _ other: KeyRow) -> Bool {
        guard row.binding.isSequence || other.binding.isSequence else {
            return row.sharesAction(with: other)
        }
        var other = other
        other.binding.combo = row.binding.combo
        return row.runsAs(other)
    }

    /// Names, on the row that took its chord, each row other profiles
    /// lose by it unasked: one this page alone gave up, or a shared one
    /// it leaves out and so never drew.
    mutating func noteEvicted() {
        let drawn = Set(
            link.rows.compactMap(\.sharedID) + link.gone.compactMap(\.sharedID)
        )
        let released = link.rows.filter {
            page.released.contains($0.row.id)
        }.compactMap { $0.ref.flatMap(before.row) }
        let left = link.gone.filter { gone in
            removal(of: gone) == .here
                || gone.openedID.map(page.released.contains) == true
        }.map(\.row)
        let hidden = before.shared.filter { !drawn.contains($0.id) }
        for was in released + left + hidden {
            guard let taker = taker(of: was) else { continue }
            for profile in before.profiles where loses(was, profile) {
                let known = reach.rows[taker]?.evicted[profile]
                reach.rows[taker]?.evicted[profile] = known ?? was
            }
        }
    }

    /// The page row on the chord of `was` that reaches past the page
    /// with no tick: a ticked profile was warned as it was ticked.
    private func taker(of was: KeyRow) -> UUID? {
        guard !was.binding.combo.isEmpty else { return nil }
        return link.rows.indices.first { at in
            let row = link.rows[at].row
            return (isShared(at) || page.picks[row.id] == nil)
                && row.layer == was.layer && !Self.isSame(row, was)
                && KeyCombo.equivalent(row.binding.combo, was.binding.combo)
        }.map { link.rows[$0].row.id }
    }

    /// Whether `profile`, not the page's, ran `was` and now has it on
    /// no chord.
    private func loses(_ was: KeyRow, _ profile: String) -> Bool {
        profile != editing
            && before.rows(for: profile).contains {
                $0.sharesChord(with: was) && Self.isSame($0, was)
            }
            && !table.rows(for: profile).contains {
                !$0.binding.combo.isEmpty && Self.isSame($0, was)
            }
    }
}

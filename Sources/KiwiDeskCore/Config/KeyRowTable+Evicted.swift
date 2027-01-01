import Foundation

/// What other profiles lose to an edit that did not mean it (#4382,
/// #4400): read off what each ran before and runs now.
extension KeyPageEdit {
    /// Names each such row on the page row that took its chord.
    mutating func noteEvicted() {
        for profile in before.profiles where profile != editing {
            for was in lost(by: profile) where !isMeant(was, profile) {
                guard let taker = taker(of: was, in: profile) else {
                    continue
                }
                let known = reach.rows[taker]?.evicted[profile]
                reach.rows[taker]?.evicted[profile] = known ?? was
            }
        }
    }

    /// The rows `profile` ran whose action it now has on no chord.
    private func lost(by profile: String) -> [KeyRow] {
        let now = table.rows(for: profile).filter {
            !$0.binding.combo.isEmpty
        }
        // A row's key is built from its text: once each, not per pair.
        let actions = Set(
            now.filter { !$0.binding.isSequence }.compactMap(\.key)
        )
        let sequences = now.filter(\.binding.isSequence)
        return before.rows(for: profile).filter { was in
            guard !was.binding.combo.isEmpty else { return false }
            guard !was.binding.isSequence else {
                return !sequences.contains { Self.isSame($0, was) }
            }
            return was.key.map { !actions.contains($0) } ?? false
        }
    }

    /// Whether the page's own act on the row `was` reaches `profile`:
    /// its removal, or an edit of it. A released row's does only where
    /// the profile has the row as the page does now (#4401).
    private func isMeant(_ was: KeyRow, _ profile: String) -> Bool {
        link.gone.contains { gone in
            removes(gone, from: profile) && !isGivenUp(gone.openedID)
                && stands(was, for: gone.row, gone.sharedID, in: profile)
        }
            || link.rows.indices.contains { at in
                let linked = link.rows[at]
                guard isEdit(linked), reaches(at, profile),
                    !isGivenUp(linked.row.id) || runs(linked.row, profile),
                    let old = linked.ref.flatMap(before.row)
                else { return false }
                return stands(was, for: old, linked.sharedID, in: profile)
            }
            || isCountedOut(was, of: profile)
    }

    /// Whether `profile` has the page's `row`, on a key.
    private func runs(_ row: KeyRow, _ profile: String) -> Bool {
        !row.binding.combo.isEmpty
            && table.rows(for: profile).contains { $0.runsAs(row) }
    }

    /// Whether `was` is what `profile` has of the page's row `old`: the
    /// shared row or its own copy of it, or the row they own together.
    private func stands(
        _ was: KeyRow,
        for old: KeyRow,
        _ sharedID: UUID?,
        in profile: String
    ) -> Bool {
        guard sharedID == nil else { return was.runsAs(old) }
        return before.twins(of: old, in: editing)[profile] == was.id
    }

    /// Whether this page alone gave the row's key up.
    private func isGivenUp(_ id: UUID?) -> Bool {
        id.map(page.released.contains) ?? false
    }

    /// The page row that has the chord of `was` in `profile`. A shared
    /// one takes it from a profile that leaves it out too (#4392).
    private func taker(of was: KeyRow, in profile: String) -> UUID? {
        link.rows.indices.first { at in
            let row = link.rows[at].row
            return reaches(at, profile) && !Self.isSame(row, was)
                && row.sharesChord(with: was)
        }.map { link.rows[$0].row.id }
    }

    private func reaches(_ at: Int, _ profile: String) -> Bool {
        isShared(at) || reached(at).contains(profile)
    }
}

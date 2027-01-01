import Foundation

/// What an answer for every profile reaches: each profile the checklist
/// counts, which is every one that runs the row, shared or its own, and
/// whatever it says of it (#4420, #4440).
extension KeyPageEdit {
    /// Whether the page's row `row` is others' too. One this page alone
    /// owns is nobody else's, and its trash asks nothing.
    private func isCounted(_ row: KeyRow, _ sharedID: UUID?) -> Bool {
        sharedID != nil || !before.twins(of: row, in: editing).isEmpty
    }

    /// Takes the page's own row `gone` out of each profile its removal
    /// names, a shared one that runs the same with it.
    mutating func removeCounted(_ gone: KeyPageLink.Gone) {
        guard isCounted(gone.row, gone.sharedID) else { return }
        if removal(of: gone) == .everywhere {
            table.shared.removeAll { $0.runsAs(gone.row) }
        }
        let same = table.shared.filter { $0.runsAs(gone.row) }.map(\.id)
        for other in table.profiles
        where other != editing && removes(gone, from: other) {
            table.own[other]?.removeAll { $0.runsAs(gone.row) }
            table.marks[other, default: []].formUnion(same)
        }
    }

    /// Takes the key a page row lost for every profile from each other
    /// row that ran the same, which keeps its own words.
    mutating func settleCleared() {
        let onPage = Set(written.values)
        for linked in link.rows where isCleared(linked) {
            guard let was = linked.ref.flatMap(before.row) else { continue }
            for at in table.shared.indices
            where !onPage.contains(table.shared[at].id)
                && table.shared[at].runsAs(was)
            {
                table.shared[at].binding.combo = ""
            }
            for other in table.profiles where other != editing {
                table.own[other] = table.own[other]?.map { row in
                    guard row.runsAs(was) else { return row }
                    var row = row
                    row.binding.combo = ""
                    return row
                }
            }
        }
    }

    /// Whether a page row gave its key up for everyone it is counted
    /// for: neither here alone, nor in the profiles a tick or a rename
    /// names, which `reachOthers` writes.
    private func isCleared(_ linked: KeyPageLink.Row) -> Bool {
        let id = linked.row.id
        guard linked.row.binding.combo.isEmpty, !page.released.contains(id),
            let was = linked.ref.flatMap(before.row),
            !was.binding.combo.isEmpty, let standing = reach.rows[id],
            standing.isOthersToo, !standing.isNarrowed
        else { return false }
        if case .listed? = page.picks[id] { return false }
        return true
    }

    /// Whether an answer for every profile took the row `was`.
    func isCountedOut(_ was: KeyRow, of profile: String) -> Bool {
        link.gone.contains { gone in
            gone.sharedID == nil && removal(of: gone) != nil
                && removes(gone, from: profile) && was.runsAs(gone.row)
                && isCounted(gone.row, nil)
        }
            || link.rows.contains { linked in
                isCleared(linked)
                    && linked.ref.flatMap(before.row)?.runsAs(was) == true
            }
    }

    /// A row that turns shared takes the place of the shared ones of its
    /// action the page no longer has: one key for one action (#4395,
    /// #4457). Beside another the page still shows it is a further key,
    /// and replaces only what left in this Save. A profile that runs
    /// another row on that chord keeps the old one.
    mutating func settleReplaced() {
        let onPage = Set(link.rows.compactMap(\.sharedID))
            .union(written.values)
        for (at, id) in written where link.rows[at].sharedID == nil {
            guard let new = table.row(.shared(id)),
                !new.binding.combo.isEmpty
            else { continue }
            let isFurther = link.rows.contains {
                $0.sharedID != nil && $0.row.sharesAction(with: new)
            }
            let old = Set(
                table.shared.filter { row in
                    !onPage.contains(row.id) && row.sharesAction(with: new)
                        && (!isFurther
                            || link.gone.contains { $0.sharedID == row.id })
                }.map(\.id)
            )
            guard !old.isEmpty else { continue }
            var kept: Set<UUID> = []
            for profile in table.profiles where profile != editing {
                let held = table.rows(for: profile)
                let runs = Set(held.map(\.id))
                // A row of its own that runs the same is that key too.
                if held.contains(where: { $0.runsAs(new) }) {
                    table.marks[profile, default: []].formUnion(
                        old.intersection(runs)
                    )
                } else {
                    kept.formUnion(old.intersection(runs))
                }
            }
            table.shared.removeAll {
                old.contains($0.id) && !kept.contains($0.id)
            }
        }
    }
}

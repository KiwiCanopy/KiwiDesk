import Foundation

/// What the edited page's rows do in the profiles it is not of. Each
/// profile's rows are decided against the files and then written
/// together, so the page's order says nothing.
extension KeyPageEdit {
    /// One page row as another profile takes it.
    private struct Taken {
        let linked: KeyPageLink.Row
        /// The shared row the profile joins; nil for a row of its own.
        var joins: UUID?
        /// The profile's own row it is an edit of.
        var twin: UUID?
        /// The profile's rows it takes the place of, shared or own.
        var gone: Set<UUID> = []
        /// Whether the profile runs it already.
        var has = false
    }

    mutating func reachOthers() {
        for profile in table.profiles where profile != editing {
            var taken = link.rows.indices
                .filter { reached($0).contains(profile) }
                .map { taking($0, for: profile) }
            settleHeld(&taken, for: profile)
            refuseClashes(&taken, for: profile)
            write(taken, for: profile)
        }
    }

    /// The other profiles the page's row `at` is written in.
    func reached(_ at: Int) -> Set<String> {
        let row = link.rows[at].row
        let members: Set<String>
        switch reach.rows[row.id]?.written {
        case .shared(let joining)?: members = joining
        case .listed(let listed)?: members = listed
        case nil: members = []
        }
        return members.intersection(holders[row.layer] ?? [])
    }

    private func taking(_ at: Int, for profile: String) -> Taken {
        let linked = link.rows[at]
        var taken = Taken(linked: linked, joins: written[at])
        if taken.joins != nil {
            taken.gone = Set(
                replaced(profile, linked).filter(\.isOwn).map(\.row.id)
            )
        } else {
            // The row it was goes along, under another action too.
            taken.twin = linked.ref.flatMap(before.row).flatMap {
                before.twins(of: $0, in: editing)[profile]
            }
            taken.gone = Set(
                [taken.twin, linked.sharedID].compactMap { $0 }
            )
        }
        return taken
    }

    func isEdit(_ linked: KeyPageLink.Row) -> Bool {
        linked.ref.flatMap(before.row).map { !$0.runsAs(linked.row) } ?? true
    }

    /// Finds the rows of its own `profile` runs already, once every row
    /// that moves has left: two keys can trade places. A profile that
    /// had the row a taken one was keeps its other keys.
    private func settleHeld(_ taken: inout [Taken], for profile: String) {
        let moving = Set(
            taken.filter { $0.joins == nil && isEdit($0.linked) }
                .flatMap(\.gone)
        )
        // An own row that moves uncovers the shared one under it.
        var left = table
        left.own[profile]?.removeAll { moving.contains($0.id) }
        let held = left.rows(for: profile).filter {
            !moving.contains($0.id)
        }
        for at in taken.indices where taken[at].joins == nil {
            let linked = taken[at].linked
            taken[at].has = held.contains { $0.runsAs(linked.row) }
            if !taken[at].has, taken[at].twin == nil {
                taken[at].gone.formUnion(
                    replaced(profile, linked).map(\.row.id)
                )
            }
        }
        taken.removeAll { $0.has && !isEdit($0.linked) }
    }

    /// The rows of the action `profile` had that a tick replaces: not
    /// one the page still has, nor its own additions beside a shared one.
    private func replaced(_ profile: String, _ linked: KeyPageLink.Row)
        -> [KeyRowTable.Held]
    {
        let had = before.held(by: profile).filter {
            $0.row.sharesAction(with: linked.row)
        }
        let hasShared = had.contains { !$0.isOwn }
        return had.filter { held in
            !(held.isOwn && hasShared)
                && !link.rows.contains {
                    $0.sharedID == held.row.id || $0.row.runsAs(held.row)
                }
        }
    }

    /// Drops each row whose chord a row that stays contests with a key
    /// sequence. A refused row keeps what it would have replaced, whose
    /// chord no other takes then.
    private func refuseClashes(_ taken: inout [Taken], for profile: String) {
        let held = table.rows(for: profile)
        let mine = Set((table.own[profile] ?? []).map(\.id))
        let leaving = Set(taken.flatMap(\.gone))
        while true {
            let gone = Set(taken.flatMap(\.gone))
            let kept = leaving.subtracting(gone)
            let before = taken.count
            taken.removeAll { one in
                held.contains { row in
                    !gone.contains(row.id)
                        && row.sharesChord(with: one.linked.row)
                        && !row.runsAs(one.linked.row)
                        && (one.joins == nil || mine.contains(row.id))
                        && (kept.contains(row.id)
                            || !one.has
                                && KeyRowTable.clashes(
                                    row,
                                    one.linked.row
                                ))
                }
            }
            if taken.count == before { return }
        }
    }

    private mutating func write(_ taken: [Taken], for profile: String) {
        guard !taken.isEmpty else { return }
        let gone = Set(taken.flatMap(\.gone))
        let shared = Set(table.shared.map(\.id))
        table.marks[profile, default: []].formUnion(gone.intersection(shared))
        for one in taken {
            if let id = one.joins { table.marks[profile]?.remove(id) }
        }
        let new = taken.filter { $0.joins == nil && !$0.has }
        var placed: Set<UUID> = []
        var rows: [KeyRow] = []
        for row in table.own[profile] ?? [] {
            guard gone.contains(row.id) else {
                let isRival = taken.contains {
                    !$0.has && $0.linked.row.sharesChord(with: row)
                        && !($0.joins != nil
                            && $0.linked.row.isWritten(as: row))
                }
                if !isRival { rows.append(row) }
                continue
            }
            // Its successor stands in its place.
            for one in new
            where one.gone.contains(row.id)
                && placed.insert(one.linked.row.id).inserted
            {
                rows.append(own(one, over: one.twin == row.id ? row : nil))
            }
        }
        for one in new where !placed.contains(one.linked.row.id) {
            rows.append(own(one, over: nil))
        }
        table.own[profile] = rows
    }

    /// A row of the profile's own, in the words it had for `old`.
    private func own(_ taken: Taken, over old: KeyRow?) -> KeyRow {
        guard let old else { return taken.linked.row }
        return KeyRow(
            layer: old.layer,
            binding: worded(taken.linked, over: old.binding)
        )
    }
}

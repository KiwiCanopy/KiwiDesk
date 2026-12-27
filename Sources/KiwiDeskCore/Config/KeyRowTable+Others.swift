import Foundation

/// What the edited page's rows do in the profiles it is not of.
extension KeyPageEdit {
    mutating func reachOthers() {
        let moving = movingTwins()
        for at in link.rows.indices {
            for profile in reached(at) {
                if let id = written[at] {
                    join(profile, to: id, link.rows[at])
                } else {
                    give(profile, link.rows[at], moving: moving)
                }
            }
        }
    }

    /// The other profiles the page's row `at` is written in.
    private func reached(_ at: Int) -> [String] {
        let row = link.rows[at].row
        let members: Set<String>
        switch reach.rows[row.id]?.written {
        case .shared(let joining)?: members = joining
        case .listed(let listed)?: members = listed
        case nil: members = []
        }
        let holding = holders[row.layer] ?? []
        return table.profiles.filter {
            $0 != editing && members.contains($0) && holding.contains($0)
        }
    }

    /// The rows an edit on this page takes along in the profiles that
    /// were given them too. None still answers for what it was: two
    /// keys can trade places.
    private func movingTwins() -> Set<UUID> {
        var result: Set<UUID> = []
        for at in link.rows.indices where written[at] == nil {
            guard let was = link.rows[at].ref.flatMap(before.row),
                !was.runsAs(link.rows[at].row)
            else { continue }
            let twins = before.twins(of: was, in: editing)
            result.formUnion(reached(at).compactMap { twins[$0] })
        }
        return result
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

    /// `profile` takes the shared row `id` in place of its own.
    private mutating func join(
        _ profile: String,
        to id: UUID,
        _ linked: KeyPageLink.Row
    ) {
        let mine = table.own[profile] ?? []
        let rivals = mine.filter {
            $0.sharesChord(with: linked.row)
                && !$0.sharesAction(with: linked.row)
        }
        guard !rivals.contains(where: { KeyRowTable.clashes($0, linked.row) })
        else { return }
        table.marks[profile]?.remove(id)
        let old = Set(
            replaced(profile, linked).filter(\.isOwn).map(\.row.id)
        ).union(rivals.map(\.id))
        table.own[profile] = mine.filter { !old.contains($0.id) }
    }

    /// `profile` gets its own copy of a row that is not everyone's.
    private mutating func give(
        _ profile: String,
        _ linked: KeyPageLink.Row,
        moving: Set<UUID>
    ) {
        let held = table.rows(for: profile)
        let was = linked.ref.flatMap(before.row)
        let isEdit = was.map { !$0.runsAs(linked.row) } ?? true
        // The row it was goes along, under another action too, and a
        // profile that had that row keeps its other keys.
        let twin = was.flatMap { before.twins(of: $0, in: editing)[profile] }
        let origin = Set([twin, linked.sharedID].compactMap { $0 })
        let has = held.contains {
            $0.runsAs(linked.row) && !moving.contains($0.id)
                && !(isEdit && origin.contains($0.id))
        }
        guard isEdit || !has else { return }
        let gone =
            has
            ? origin
            : twin == nil
                ? origin.union(replaced(profile, linked).map(\.row.id))
                : origin
        let clash = held.contains {
            !gone.contains($0.id) && $0.sharesChord(with: linked.row)
                && KeyRowTable.clashes($0, linked.row)
        }
        guard !clash else { return }
        let shared = Set(table.shared.map(\.id))
        table.marks[profile, default: []].formUnion(gone.intersection(shared))
        var mine = table.own[profile] ?? []
        let place = mine.firstIndex { gone.contains($0.id) }
        mine.removeAll {
            gone.contains($0.id)
                || (!has && $0.sharesChord(with: linked.row))
        }
        if !has {
            mine.insert(linked.row, at: min(place ?? mine.count, mine.count))
        }
        table.own[profile] = mine
    }
}

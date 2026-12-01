import KiwiDeskCore

extension ProfilesFamilyRows {
    /// The card's groups over its Desktop rows: `rows` once per
    /// count, then the orphans — each bound entry naming no saved
    /// profile, by its label, on the row it is bound to.
    static func bindingGroups(
        rows: [DesktopRow],
        counts: BindingCounts,
        resolver: BindingResolver
    ) -> [BindingGroup] {
        var groups = counts.all.map {
            BindingGroup.count($0, leads: $0 == counts.leading, rows: rows)
        }
        let orphans = rows.flatMap { row in
            let orphans = (row.binding?.entries ?? [])
                .filter { resolver.name(of: $0) == nil }
            return unique(orphans.map(\.name)).map { name in
                OrphanBinding(
                    row: row,
                    profile: name,
                    unreadable: orphans.contains {
                        $0.name == name && resolver.isUnreadable($0)
                    }
                )
            }
        }
        if !orphans.isEmpty { groups.append(.orphans(orphans)) }
        return groups
    }

    /// `labels` once each, in order.
    fileprivate static func unique(_ labels: [String]) -> [String] {
        var seen = Set<String>()
        return labels.filter { seen.insert($0).inserted }
    }
}

extension ProfilesFamilyRows {
    /// The Screen count menu's choices (#3644): the connected
    /// count first, known to a profile or not, then every other
    /// count a saved profile knows, ascending.
    static func countChoices(
        _ counts: BindingCounts,
        connected: Int
    ) -> [Int] {
        let lead =
            connected > 0 && !counts.displaysUnknown
            ? [connected] : []
        return lead + counts.all.filter { !lead.contains($0) }.sorted()
    }

    /// The count the card shows: the pick while it is still a
    /// choice, else the first choice.
    static func shownCount(picked: Int?, choices: [Int]) -> Int? {
        if let picked, choices.contains(picked) { return picked }
        return choices.first
    }

    /// The groups the card draws: the shown count's own, then the
    /// orphans, which belong to no count.
    static func groups(
        _ groups: [BindingGroup],
        showing count: Int?
    ) -> [BindingGroup] {
        groups.filter {
            switch $0 {
            case .count(let shown, _, _): return shown == count
            case .orphans: return true
            }
        }
    }
}

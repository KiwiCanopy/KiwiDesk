import KiwiDeskCore

/// The order of the draft's lineups (#3821 ruling 8): a lineup moves
/// among those of its own screen count, the order Next and Previous
/// walk, by the row menu or a drag (#4152 ▸ lane 8).
extension SettingsModel {
    /// The names of the lineups of `name`'s screen count, in order.
    func lineupPeers(of name: String) -> [String] {
        guard let count = config.lineups.named(name)?.count else { return [] }
        return config.lineups.filter { $0.count == count }.map(\.name)
    }

    /// `name`'s peers with it `delta` places on, nil past an end.
    private func lineupOrder(_ name: String, by delta: Int) -> [String]? {
        var order = lineupPeers(of: name)
        guard let from = order.firstIndex(of: name),
            order.indices.contains(from + delta)
        else { return nil }
        order.swapAt(from, from + delta)
        return order
    }

    func canMoveLineup(_ name: String, by delta: Int) -> Bool {
        lineupOrder(name, by: delta) != nil
    }

    func moveLineup(_ name: String, by delta: Int) {
        lineupOrder(name, by: delta).map(reorderLineups)
    }

    /// Puts the lineups of one screen count in the order `names`
    /// gives, in the places they hold now, so the other counts'
    /// stay where they are. No write where `names` is not that
    /// whole group, or changes nothing.
    func reorderLineups(_ names: [String]) {
        let peers = names.first.map(lineupPeers(of:)) ?? []
        guard names != peers, names.count == peers.count,
            Set(names) == Set(peers)
        else { return }
        var list = config.lineups
        let moved = names.compactMap(list.named)
        let places = list.indices.filter { peers.contains(list[$0].name) }
        for (place, lineup) in zip(places, moved) { list[place] = lineup }
        config.lineups = list
    }
}

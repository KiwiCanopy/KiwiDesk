import KiwiDeskCore

/// The order of the draft's lineups (#3821 ruling 8): a lineup moves
/// among those of its own screen count, the order Next and Previous
/// walk, by the row menu or a drag (#4152 ▸ lane 8).
extension SettingsModel {
    /// The names of the lineups of `name`'s screen count, in order.
    func lineupPeers(of name: String) -> [String] {
        config.lineups.peers(of: name)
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
        let list = config.lineups.reordering(names)
        if list != config.lineups { config.lineups = list }
    }
}

import KiwiDeskCore

/// What the draft's lineups diff, revert and save against (#3821):
/// the baseline's, carried along the Space and area edits the draft
/// logged, and paired with the draft's own by the rename log.
extension SettingsModel {
    /// `lineups`, stored or live, under `draft`'s Spaces and areas;
    /// nil is the model's own draft. A merge whose area is back, its
    /// split reverted, no longer counts.
    func carried(
        _ lineups: [Lineup],
        onto draft: GuiConfig? = nil
    ) -> [Lineup] {
        var merged = screenNumbering.mergedAreas
        if !merged.isEmpty {
            let slots = Set(lineupPlaces.slots)
            merged.removeAll { slots.contains($0.vanished) }
        }
        return cleanConfig.carrying(
            lineups,
            onto: draft ?? config,
            renamed: screenNumbering.renamedSpaces,
            merged: merged
        )
    }

    /// The baseline the diff rows read.
    var diffBaseline: GuiConfig {
        var clean = cleanConfig
        clean.lineups = carried(clean.lineups)
        return clean
    }

    /// What a Save of the live profile stores: the draft's edits over
    /// live's lineups as they are now, a `define_lineup` left out.
    var committedLineups: [Lineup] {
        config.lineups.rebased(
            from: carried(cleanConfig.lineups),
            onto: carried(core.lineups.stored),
            renamed: lineupRenames
        )
    }

    /// The renames that still pair a stored lineup with a drafted
    /// one, stored name → draft name.
    var lineupRenames: [String: String] {
        screenNumbering.renamedLineups.filter { from, to in
            cleanConfig.lineups.named(from) != nil
                && config.lineups.named(to) != nil
        }
    }

    /// Logs a rename `config` took. A lineup deleted under `new`
    /// loses its entry to the one that has the name now.
    func logLineupRename(from old: String, to new: String) {
        var log = screenNumbering.renamedLineups
        let stored = log.first { $0.value == old }?.key ?? old
        log = log.filter { $0.value != new }
        log[stored] = new
        screenNumbering.renamedLineups = log.filter { $0.key != $0.value }
    }

    /// The baseline a deleted Space comes back from: its cells in
    /// the lineups under their draft names.
    func baseline(restoring space: SpaceID) -> GuiConfig {
        var holding = config
        if !holding.spaces.contains(space) { holding.spaces.append(space) }
        var clean = cleanConfig
        clean.lineups = carried(clean.lineups, onto: holding)
        for (from, to) in lineupRenames {
            guard
                let at = cleanConfig.lineups.firstIndex(where: {
                    $0.name == from
                })
            else { continue }
            clean.lineups[at].name = to
        }
        return clean
    }

    /// The ↺ of a lineup's diff row: a rename goes back with its
    /// shortcuts, a deleted lineup returns in its place, an added one
    /// leaves, and a row naming none takes the baseline's order.
    func revertLineup(_ name: String?) {
        let clean = carried(cleanConfig.lineups)
        guard let name else {
            let order = clean.map(\.name)
            config.lineups = config.lineups.enumerated().sorted {
                let a = order.firstIndex(of: $0.element.name) ?? order.count
                let b = order.firstIndex(of: $1.element.name) ?? order.count
                return a == b ? $0.offset < $1.offset : a < b
            }
            .map(\.element)
            return
        }
        guard let stored = clean.storedName(of: name, lineupRenames),
            let at = clean.firstIndex(where: { $0.name == stored })
        else {
            deleteLineup(name)
            return
        }
        var held = name
        if config.lineups.named(name) == nil {
            // Back under the name its shortcuts hold, so the rename
            // below takes them along.
            var lineup = clean[at]
            held = screenNumbering.renamedLineups[stored] ?? stored
            lineup.name = held
            config.lineups.insert(
                lineup,
                at: min(at, config.lineups.count)
            )
        }
        if held != stored, renameLineup(from: held, to: stored) {
            held = stored
        }
        editLineup(held) { $0 = clean[at] }
    }
}

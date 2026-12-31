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
        cleanConfig.carrying(
            lineups,
            onto: draft ?? config,
            renamed: draftLog.spaces,
            merged: standingMerges
        )
    }

    private var standingMerges: [ScreenAreaRemap] {
        var merged = draftLog.mergedAreas
        if !merged.isEmpty {
            let slots = Set(lineupPlaces.slots)
            merged.removeAll { slots.contains($0.vanished) }
        }
        return merged
    }

    /// Renames the draft's lineup `name` to `stored`, numbered where a
    /// new one took that name.
    private func giveBack(_ stored: String, to name: String) {
        guard config.lineups.named(name) != nil else { return }
        var free = stored
        var number = 2
        while config.lineups.named(free) != nil {
            free = "\(stored) \(number)"
            number += 1
        }
        renameLineup(from: name, to: free)
    }

    /// `edit`, a write from outside, in the draft's names and areas.
    /// A lineup the draft renamed to the name a keep brings gets its
    /// stored name back first, or the kept one would replace it.
    func inDraft(_ edit: LiveProfileEdit) -> LiveProfileEdit {
        if case .kept(let leaves) = edit {
            for kept in leaves.lineups
            where draftLog.lineups.names[kept.name] == nil {
                if let stored = draftLog.lineups.storedName(of: kept.name),
                    stored != kept.name
                {
                    giveBack(stored, to: kept.name)
                }
            }
        }
        let named = edit.inNames(
            spaces: draftLog.spaces.names,
            lineups: draftLog.lineups.names
        )
        guard case .kept(var leaves) = named else { return named }
        for at in leaves.lineups.indices {
            for remap in standingMerges {
                leaves.lineups[at].lineup?.apply(remap)
            }
        }
        return .kept(leaves)
    }

    /// The baseline the diff rows and every ↺ read, under the draft's
    /// Space names (#4435).
    var diffBaseline: GuiConfig {
        var clean = draftLog.replayed(cleanConfig, onto: config)
        // The saved ones: `carried` renames their Spaces itself.
        clean.lineups = carried(cleanConfig.lineups)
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

    /// The lineup renames that still pair.
    var lineupRenames: RenameLog<String> {
        draftLog.lineups.pairs(
            stored: Set(cleanConfig.lineups.map(\.name)),
            drafted: Set(config.lineups.map(\.name))
        )
    }

    /// The baseline a deleted Space comes back from: its cells in
    /// the lineups under their draft names.
    func baseline(restoring space: SpaceID) -> GuiConfig {
        var holding = config
        if !holding.spaces.contains(space) { holding.spaces.append(space) }
        var clean = draftLog.replayed(cleanConfig, onto: holding)
        let stored = carried(cleanConfig.lineups, onto: holding)
        let renamed = lineupRenames
        clean.lineups = config.lineups.compactMap { lineup in
            var saved = renamed.storedName(of: lineup.name)
                .flatMap(stored.named)
            saved?.name = lineup.name
            return saved
        }
        return clean
    }

    /// The ↺ of a lineup's diff row: a rename goes back with its
    /// shortcuts, a deleted lineup returns in its place, an added one
    /// leaves, and naming none takes the baseline whole, as the order
    /// row's ↺ and a sync arrival ask (`RevertWriter`).
    func revertLineup(_ name: String?) {
        let clean = carried(cleanConfig.lineups)
        guard let name else {
            // Their shortcuts first, which the list does not hold.
            for (stored, held) in lineupRenames.names {
                renameLineup(from: held, to: stored)
            }
            config.lineups = clean
            return
        }
        guard let stored = lineupRenames.storedName(of: name),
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
            held = draftLog.lineups.names[stored] ?? stored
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

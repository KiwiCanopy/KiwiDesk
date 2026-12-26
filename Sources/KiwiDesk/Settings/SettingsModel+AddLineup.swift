import KiwiDeskCore

/// What Add Lineup starts from (#4152 ▸ lane 8).
enum LineupStart: CaseIterable {
    /// The Space each area shows now (#3821 ruling 8).
    case currentSpaces
    /// One new Space per area, pinned to it.
    case newSpaces
}

extension SettingsModel {
    /// What Add Lineup would write for `start`, under the first free
    /// lineup number, `init.lua`'s lineups counted; nil where no area
    /// has a Space to take, or a Save would drop the new pins.
    func lineupAddition(_ start: LineupStart) -> LineupAddition? {
        let places = lineupPlaces
        let cells: [ScreenSlotKey: SpaceID]
        switch start {
        case .currentSpaces:
            cells = places.seed(shown: shownInAreas, of: config.spaces)
        case .newSpaces:
            guard !newSpacesLosePins else { return nil }
            cells = Dictionary(
                zip(places.slots, freeSpaceNumbers(places.slots.count)),
                uniquingKeysWith: { first, _ in first }
            )
        }
        let name = KiwiCore.freeLineupName(
            among: config.lineups + core.lineups.defined
        )
        guard !cells.isEmpty,
            let lineup = Lineup(name: name, count: places.count, cells: cells)
        else { return nil }
        // In screen order, as the numbers were given.
        let spaces = places.slots.compactMap { cells[$0] }
        guard start == .newSpaces else {
            return LineupAddition(lineup: lineup, spaces: spaces, new: [])
        }
        var after = config.spaces.last
        let new = places.slots.compactMap { slot in
            cells[slot].map { space in
                defer { after = space }
                return LiveProfileEdit.SpaceAddition(
                    space,
                    AddedSpace(after: after, mode: .bsp, pin: slot, icon: nil)
                )
            }
        }
        return LineupAddition(lineup: lineup, spaces: spaces, new: new)
    }

    /// Whether another profile holds the connected screens, so a Save
    /// of the live one stores no pin and a new Space's place is lost.
    var newSpacesLosePins: Bool {
        !editingStoredProfile && !core.liveSaveStoresPins
    }

    /// Adds the lineup and any Spaces it brings as one change to the
    /// draft, and returns its name.
    @discardableResult
    func addLineup(_ made: LineupAddition) -> String {
        config.apply(.addLineup(made.lineup, spaces: made.new))
        return made.lineup.name
    }
}

/// A lineup Add Lineup would write: the Spaces it takes, in screen
/// order, and those of them it makes.
struct LineupAddition {
    let lineup: Lineup
    let spaces: [SpaceID]
    let new: [LiveProfileEdit.SpaceAddition]
}

import KiwiDeskCore

extension DesktopOverview {
    /// The lineups that can show, in definition order.
    var showableLineups: [Lineup] { lineups.filter { $0.block == nil } }

    /// `lineup`'s number in KiwiHub and the Space overview alike: nil
    /// past nine or where it cannot show.
    func number(of lineup: Lineup) -> Int? {
        showableLineups.prefix(9).firstIndex { $0.name == lineup.name }
            .map { $0 + 1 }
    }
}

/// The strip of lineups above the screens (#4229): ⌘← and ⌘→ step
/// it from anywhere, ⌘1–9 shows one at once, and nothing on the
/// screens changes until ↩. While windows ride along it takes no
/// click, step or ⌘ number; ⌃⌘1–9 drops into one (#4472).
extension DesktopsState {
    /// The lineups that can show, which the keys and the ⌘ numbers
    /// count, in definition order.
    var showableLineups: [DesktopOverview.Lineup] {
        overview.showableLineups
    }

    /// The strip as drawn: the ones that cannot show come last.
    var lineups: [DesktopOverview.Lineup] {
        showableLineups + overview.lineups.filter { $0.block != nil }
    }

    /// Whether ⌘← and ⌘→ step a lineup now; without one to step to,
    /// or while windows ride along, they stay the search field's.
    var stepsLineups: Bool { !isCarrying && !showableLineups.isEmpty }

    var selectedLineup: DesktopOverview.Lineup? {
        strip.flatMap { strip in
            overview.lineups.first { $0.name == strip.lineup }
        }
    }

    /// The ⌘ number that shows `lineup`, nil past nine or where it
    /// cannot show.
    func number(of lineup: DesktopOverview.Lineup) -> Int? {
        overview.number(of: lineup)
    }

    /// Whether `place`'s Space belongs to the selected lineup.
    func outlines(_ place: DesktopsPlace) -> Bool {
        guard let space = line(place)?.space else { return false }
        return selectedLineup?.spaces.contains(space) ?? false
    }

    /// What the strip makes of `key`; nil for a key that is the
    /// lines' own.
    mutating func lineupKey(
        _ key: JumpKey,
        repeated: Bool
    ) -> DesktopsOutcome? {
        switch key {
        case .stepLineup(let delta):
            guard stepsLineups else { return .dead }
            stepLineup(delta, wrap: !repeated)
            return .moved
        case .quick(let index, moveHere: false):
            let names = showableLineups.map(\.name)
            guard !isCarrying, names.indices.contains(index) else {
                return .dead
            }
            return .act(.showLineup(names[index]))
        default:
            break
        }
        guard let strip else {
            return entersStrip(key, repeated: repeated) ? .moved : nil
        }
        switch key {
        case .side(let delta):
            stepLineup(delta, wrap: !repeated)
            return .moved
        case .step(let delta), .page(let delta):
            leaveStrip(toward: delta)
            return .moved
        // A step leaves ⌘ held, so ⌘↓ and ⌘↑ there are ↓ and ↑.
        case .openSpace:
            leaveStrip(toward: 1)
            return .moved
        case .leaveSpace:
            leaveStrip(toward: -1)
            return .moved
        case .escape:
            leaveStrip()
            return .moved
        case .pick(moveHere: false):
            return .act(.showLineup(strip.lineup))
        case .keep:
            guard selectedLineup?.isTemporary == true else { return .dead }
            return .act(.addLineup(strip.lineup))
        default:
            return .dead
        }
    }

    /// ↑ from a column's top line enters on the current lineup, else
    /// the first; a held ↑ stops at the line (#2897).
    private mutating func entersStrip(
        _ key: JumpKey,
        repeated: Bool
    ) -> Bool {
        guard key == .step(-1), !repeated, !isCarrying, !isInside,
            let place, firstMatch(screen: place.screen) == place,
            let lineup = showableLineups.first(where: \.isCurrent)
                ?? showableLineups.first
        else { return false }
        select(lineup: lineup.name)
        return true
    }

    /// One lineup on, from the selected one, else the current one;
    /// with neither, in from the end the step walks away from.
    private mutating func stepLineup(_ delta: Int, wrap: Bool) {
        let names = showableLineups.map(\.name)
        let from =
            strip?.lineup
            ?? showableLineups.first(where: \.isCurrent)?.name
        guard let at = from.flatMap(names.firstIndex(of:)) else {
            if let end = delta > 0 ? names.first : names.last {
                select(lineup: end)
            }
            return
        }
        let next = Self.step(at, delta, count: names.count, wrap: wrap)
        select(lineup: names[next ?? at])
    }

    /// ↓ to the top line of the column the strip was entered from,
    /// ↑ round to its bottom one.
    private mutating func leaveStrip(toward delta: Int) {
        leaveStrip()
        guard let place else { return }
        let order = columnOrder(screen: place.screen)
        if let line = delta > 0 ? order.first : order.last { select(line) }
    }
}

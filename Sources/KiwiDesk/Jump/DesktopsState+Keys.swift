import KiwiDeskCore

/// Where a move lands: a Space, on whichever screen shows it.
struct DesktopsTarget: Equatable {
    let space: SpaceID
    let lastFocused: WindowID?
    /// The lineup a follow shows there (#4472), nil for a plain one.
    var lineup: String?
}

/// What a Spaces-side pick asks the controller to do (#1229). ⇧ means
/// a window moves and you stay; `follow` is ⌃'s "and follow".
enum DesktopsAction: Equatable {
    case jump(DesktopsTarget)
    case moveYours(DesktopsTarget, follow: Bool)
    case jumpWindow(WindowID)
    case moveWindowHere(WindowID)
    case swapWindowHere(WindowID)
    case drop([WindowID], DesktopsTarget, follow: Bool)
    case showLineup(String)
    /// Writes a temporary lineup into the profile (#4234).
    case addLineup(String)

    /// Whether it acts on a lineup, which a refusal then re-reads.
    var namesLineup: Bool {
        switch self {
        case .showLineup, .addLineup: true
        case .moveYours(let target, _), .drop(_, let target, _):
            target.lineup != nil
        case .jump, .jumpWindow, .moveWindowHere, .swapWindowHere:
            false
        }
    }
}

/// Why a Spaces-side press does nothing, which the panel says.
enum DesktopsRefusal: Equatable {
    case carryBlocked(DesktopOverview.Window, DesktopOverview.CarryBlock)
    /// The Space holds no window to open.
    case emptySpace
    /// The windows no Space holds are no place to move to.
    case noSpace
    /// There is no window of yours to move.
    case nothingYours
    /// Every picked window is already in that Space.
    case alreadyThere(SpaceID)
    /// No lineup for these screens shows the Space (#4472).
    case noLineup
    /// The lineup chosen by number does not show that Space.
    case notInLineup(SpaceID, String)
}

/// A press's result.
enum DesktopsOutcome: Equatable {
    /// The selection or the carry changed; nothing to run.
    case moved
    case act(DesktopsAction)
    case refuse(DesktopsRefusal)
    case close
    /// A key the side has no use for: the system beep.
    case dead
}

extension DesktopsState {
    /// The target `place` names, nil for the unfiled windows' line.
    func target(_ place: DesktopsPlace) -> DesktopsTarget? {
        guard let line = line(place), let space = line.space
        else { return nil }
        return DesktopsTarget(space: space, lastFocused: line.lastFocused)
    }

    /// One press, as `JumpKey` reads it on this side. A query
    /// matching nothing leaves the keys nowhere to land (#3624).
    mutating func press(_ key: JumpKey, repeated: Bool) -> DesktopsOutcome {
        if let outcome = lineupKey(key, repeated: repeated) {
            return outcome
        }
        if matchesNothing, key.movesOrPicks { return .dead }
        return act(key, repeated: repeated)
    }

    /// A click's press, after it selected what it landed on: a click
    /// reaches a dimmed line, so no query turns it into a beep.
    mutating func click(_ key: JumpKey) -> DesktopsOutcome {
        act(key, repeated: false)
    }

    private mutating func act(
        _ key: JumpKey,
        repeated: Bool
    ) -> DesktopsOutcome {
        switch key {
        case .step(let delta):
            if isInside {
                stepLineInside(delta, wrap: !repeated)
            } else {
                moveLine(delta, wrap: !repeated)
            }
            return .moved
        case .page(let delta):
            moveLine(delta * 4, wrap: false)
            return .moved
        case .side(let delta):
            if isInside {
                stepWindow(delta, wrap: !repeated)
            } else {
                moveScreen(delta, wrap: !repeated)
            }
            return .moved
        case .openSpace:
            if isInside { return .moved }
            if open() { return .moved }
            // Windows the query dims are no empty Space.
            let held = selectedLine.map { !$0.windows.isEmpty } ?? false
            return held ? .dead : .refuse(.emptySpace)
        case .leaveSpace:
            guard isInside else { return .dead }
            leave()
            return .moved
        case .escape:
            return escape()
        case .pick(let moveHere):
            return pick(follow: false, shift: moveHere)
        case .follow:
            return pick(follow: true, shift: false)
        case .followLineup:
            return pickLineup()
        case .quickLineup(let index):
            let names = showableLineups.map(\.name)
            guard names.indices.contains(index) else { return .dead }
            return pickLineup(named: names[index])
        case .pickUp:
            guard let window else { return .dead }
            if let block = togglePick(window),
                let found = overview.window(window)
            {
                return .refuse(.carryBlocked(found, block))
            }
            return .moved
        case .swapHere:
            guard !isCarrying, let window else { return .dead }
            return .act(.swapWindowHere(window))
        case .quick, .quickSwap, .dead, .keep, .settings, .swallow, .stepScope,
            .newWindow, .act, .stepLineup, .clipboard:
            return .dead
        }
    }

    /// Esc steps back one layer: a query typed during the carry,
    /// the carry, the Space, the search, then the panel.
    private mutating func escape() -> DesktopsOutcome {
        if queryLeadsCarry {
            setQuery("")
        } else if isCarrying {
            cancelCarry()
        } else if isInside {
            leave()
        } else if !query.isEmpty {
            setQuery("")
        } else {
            return .close
        }
        return .moved
    }

    private func pick(follow: Bool, shift: Bool) -> DesktopsOutcome {
        guard let place else { return .dead }
        if isCarrying {
            guard let target = target(place) else {
                return .refuse(.noSpace)
            }
            return drop(on: target, follow: follow)
        }
        if let window {
            if follow { return .dead }
            return .act(shift ? .moveWindowHere(window) : .jumpWindow(window))
        }
        guard let target = target(place) else {
            return shift || follow ? .refuse(.noSpace) : .dead
        }
        if shift || follow {
            guard overview.yours != nil else { return .refuse(.nothingYours) }
            return .act(.moveYours(target, follow: follow))
        }
        return .act(.jump(target))
    }

    /// The lineup a move into `space` shows, as Core picked it.
    func moveLineup(_ space: SpaceID) -> String? {
        overview.moveLineups[space]
    }

    /// Whether ⌃⌘↩ has a line to act on: a move or a drop, where a
    /// lineup can show at all.
    var offersMoveLineup: Bool {
        strip == nil && !showableLineups.isEmpty
            && (isCarrying || !isInside)
    }

    /// ⌃⌘↩ (#4472): ⌃↩'s move or drop, onto a target naming the
    /// lineup its Space is in, or `chosen` where that holds it.
    func pickLineup(named chosen: String? = nil) -> DesktopsOutcome {
        guard offersMoveLineup, let place else { return .dead }
        guard var target = target(place) else { return .refuse(.noSpace) }
        guard isCarrying || overview.yours != nil else {
            return .refuse(.nothingYours)
        }
        if let chosen, !lineups(holding: target.space).contains(chosen) {
            return .refuse(.notInLineup(target.space, chosen))
        }
        guard let lineup = chosen ?? moveLineup(target.space) else {
            return .refuse(.noLineup)
        }
        target.lineup = lineup
        return isCarrying
            ? drop(on: target, follow: true)
            : .act(.moveYours(target, follow: true))
    }

    /// The carried windows not already in `target`'s Space. With all
    /// of them there a lineup still shows, on the first.
    private func drop(
        on target: DesktopsTarget,
        follow: Bool
    ) -> DesktopsOutcome {
        let line = place(of: target.space).flatMap(line)
        let there = Set(line?.windows.map(\.id) ?? [])
        let moving = carried.filter { !there.contains($0) }
        guard !moving.isEmpty else {
            if target.lineup != nil, let first = carried.first {
                return .act(.drop([first], target, follow: follow))
            }
            return .refuse(.alreadyThere(target.space))
        }
        return .act(.drop(moving, target, follow: follow))
    }
}

extension JumpKey {
    /// A Spaces-side key that moves the selection or acts on it, which
    /// a query matching nothing turns into a beep (#3624).
    fileprivate var movesOrPicks: Bool {
        switch self {
        case .step, .page, .side, .openSpace, .pick, .follow, .followLineup,
            .quickLineup:
            true
        default: false
        }
    }
}

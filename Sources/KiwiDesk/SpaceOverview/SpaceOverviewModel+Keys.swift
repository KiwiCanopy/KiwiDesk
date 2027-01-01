import AppKit
import KiwiDeskCore

/// Keys, the search and the lineups.
extension SpaceOverviewModel {
    func press(_ key: SpaceOverviewKey, repeated: Bool = false) {
        guard !repeated || key.repeats else { return }
        guard lift == nil else {
            // Esc puts the window back; no other key acts on it.
            return key == .escape ? drop(cancel: true) : onDeadKey()
        }
        if isSaying {
            clearLine()
            onChange()
        }
        if carry.isActive, pressCarrying(key) { return }
        switch key {
        case .step(let way): step(way, repeated: repeated)
        case .match(let forward): stepMatch(forward, repeated: repeated)
        case .jump: pick(lineup: nil)
        case .jumpWithLineup:
            guard let name = lineup else { return onDeadKey() }
            pick(lineup: name)
        case .lineup(let number):
            guard
                let choice = lineupChoices.first(where: {
                    $0.number == number
                })
            else { return onDeadKey() }
            pick(lineup: choice.name)
        case .newSpace:
            makeSpace()
        case .pictures:
            offersPictures ? onPictures() : onDeadKey()
        case .escape:
            query.isEmpty ? onClose() : search("")
        case .pickUp: togglePick()
        case .act(let act): self.act(act)
        case .dead, .dropFollow, .swap: onDeadKey()
        }
    }

    /// The keys that mean another thing while windows are picked up;
    /// whether this was one.
    private func pressCarrying(_ key: SpaceOverviewKey) -> Bool {
        switch key {
        case .jump: dropCarry()
        case .dropFollow: dropCarry(follow: true)
        case .swap: swapCarry()
        case .jumpWithLineup, .lineup, .act: onDeadKey()
        case .escape where query.isEmpty: cancelCarry()
        default: return false
        }
        return true
    }

    /// Whether the line shows its keys, and the way to pictures with
    /// them.
    var offersPictures: Bool {
        lacksPictures && lift == nil && !isSaying && query.isEmpty
            && !showsLineups && !carry.isActive
    }

    /// Makes a Space below the selected one and goes to it, in the
    /// overview alone. A search has no place for one.
    private func makeSpace() {
        guard query.isEmpty, let beside = selection?.space,
            let made = doors.newSpace(beside)
        else { return onDeadKey() }
        reload()
        for column in columns {
            guard let index = column.index(of: made) else { continue }
            column.spaces[index].grow.x = 0
            land(on: index, in: column)
        }
    }

    // MARK: stepping

    private func step(_ way: SpaceOverviewStep.Way, repeated: Bool) {
        guard query.isEmpty else {
            return stepMatch(
                way == .right || way == .down,
                repeated: repeated
            )
        }
        guard let selection, let column = column(of: selection.display),
            let index = column.index(of: selection.space)
        else { return onDeadKey() }
        // The windows that stand in a gap are no step.
        closeCarryRoom()
        let next = selection.window.flatMap {
            SpaceOverviewStep.next(from: $0, way, in: column.spaces[index])
        }
        if let next { return select(next, in: index, of: column) }
        guard way.isSideways else {
            let beside = index + (way == .down ? 1 : -1)
            guard column.spaces.indices.contains(beside) else {
                return onDeadKey()
            }
            return land(on: beside, in: column)
        }
        // A held key stops at the screen's last window.
        guard !repeated, let beside = neighbor(of: column, way) else {
            return onDeadKey()
        }
        land(on: beside.middle, in: beside)
    }

    /// The next screen that way, by where the screens stand.
    private func neighbor(
        of column: SpaceOverviewColumn,
        _ way: SpaceOverviewStep.Way
    ) -> SpaceOverviewColumn? {
        let right = way == .right
        return
            columns
            .filter {
                !$0.spaces.isEmpty
                    && (right
                        ? $0.frame.midX > column.frame.midX
                        : $0.frame.midX < column.frame.midX)
            }
            .min {
                abs($0.frame.midX - column.frame.midX)
                    < abs($1.frame.midX - column.frame.midX)
            }
    }

    // MARK: searching

    func search(_ text: String) {
        guard text != query else { return }
        // The field takes its text back.
        guard lift == nil else { return onChange() }
        clearLine()
        closeCarryRoom()
        query = JumpSearch.isBlank(text) ? "" : text
        matches = found()
        guard !query.isEmpty else {
            if let space = selectedSpace,
                let column = selection.flatMap({ column(of: $0.display) }),
                let index = column.index(of: space.id)
            {
                land(on: index, in: column)
            } else if let column = columns.first {
                land(on: column.middle, in: column)
            }
            return onChange()
        }
        if let first = matches.first {
            show(first)
        } else {
            selection?.window = nil
            onAnnounce(SpaceOverviewText.noMatch)
        }
        onChange()
    }

    func found() -> [WindowID] {
        guard !query.isEmpty else { return [] }
        let windows = columns.flatMap(\.spaces).flatMap { space in
            space.line.windows.filter { space.window($0.id) != nil }
        }
        return SpaceOverviewSearch.matches(windows, query)
    }

    /// Whether search fades `id`.
    func fades(_ id: WindowID) -> Bool {
        !query.isEmpty && !matches.contains(id)
    }

    /// The selected match's place, from 1, among several.
    var matchCount: (number: Int, of: Int)? {
        guard matches.count > 1 else { return nil }
        let index = selection?.window.flatMap(matches.firstIndex) ?? 0
        return (index + 1, matches.count)
    }

    private func stepMatch(_ forward: Bool, repeated: Bool) {
        guard matches.count > 1 else { return onDeadKey() }
        let index = selection?.window.flatMap(matches.firstIndex) ?? 0
        let next = index + (forward ? 1 : -1)
        // A list wraps on a fresh press alone.
        guard matches.indices.contains(next) || !repeated else {
            return onDeadKey()
        }
        show(matches[(next + matches.count) % matches.count])
    }

    private func show(_ id: WindowID) {
        guard let (column, index) = place(of: id) else { return }
        select(id, in: index, of: column)
    }

    // MARK: picking

    /// A click on a Space or a window in it goes there.
    func click(
        _ space: SpaceID,
        _ window: WindowID?,
        of column: SpaceOverviewColumn
    ) {
        guard !isOver, let index = column.index(of: space) else { return }
        clearLine()
        if dropsCarry(column.spaces[index], window) { return }
        if let window {
            select(window, in: index, of: column)
        } else {
            land(on: index, in: column)
        }
        carry.isActive ? dropCarry() : pick(lineup: nil)
    }

    func pick(lineup: String?) {
        guard let selection, query.isEmpty || !matches.isEmpty else {
            return onDeadKey()
        }
        onPick(Pick(selection: selection, lineup: lineup))
    }

    /// The lineup ⌃⌘↩ shows with the selected Space, nil for none.
    var lineup: String? {
        guard query.isEmpty || !matches.isEmpty else { return nil }
        return selection.flatMap { overview.moveLineups[$0.space] }
    }

    struct LineupChoice: Equatable {
        let number: Int
        let name: String
    }

    /// What ⌃⌘1–9 offer for the selected Space, under KiwiHub's
    /// numbers; none where one lineup holds it, since ⌃⌘↩ says it all.
    var lineupChoices: [LineupChoice] {
        guard lineup != nil, let space = selection?.space else { return [] }
        let holding = overview.showableLineups
            .filter { $0.spaces.contains(space) }
            .compactMap { lineup in
                overview.number(of: lineup).map {
                    LineupChoice(number: $0, name: lineup.name)
                }
            }
        return holding.count > 1 ? holding : []
    }

    /// Whether the held keys ask for the lineups.
    var showsLineups: Bool {
        modifiers == [.control, .command] && lineup != nil && !carry.isActive
    }

    // MARK: modifiers

    func latchOpener(_ flags: NSEvent.ModifierFlags) {
        opener.latch(flags)
        noteModifiers(flags)
    }

    func noteModifiers(_ held: NSEvent.ModifierFlags) {
        opener.note(held)
        let fresh = opener.fresh(held).intersection(OpenerModifiers.all)
        let held = held.intersection(OpenerModifiers.all)
        guard fresh != modifiers || held != self.held else { return }
        modifiers = fresh
        self.held = held
        onChange()
    }
}

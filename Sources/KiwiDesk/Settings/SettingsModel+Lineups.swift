import Foundation
import KiwiDeskCore

/// Where the draft lays each Space out on the connected screens, by
/// slot: what the Lineups card offers per area and greys a cell by
/// (#3821 ruling 3). Read once per render, never per cell.
struct LineupPlaces: Equatable {
    /// The connected screen count.
    let count: Int
    /// Every connected area, in screen order.
    let slots: [ScreenSlotKey]
    /// Each draft Space's slot.
    let slotOf: [SpaceID: ScreenSlotKey]

    /// The draft's Spaces living in `slot`, in list order.
    func spaces(in slot: ScreenSlotKey, of list: [SpaceID]) -> [SpaceID] {
        list.filter { slotOf[$0] == slot }
    }

    /// `lineup` as these places show it.
    func reading(_ lineup: Lineup) -> LineupReading {
        LineupReading(
            lineup: lineup,
            connectedCount: count,
            slot: { slotOf[$0] },
            shown: { _ in false }
        )
    }

    /// What Add Lineup starts from (ruling 8): each area's shown
    /// Space. One the draft moved away gives way to the area's first
    /// Space; an area with none is left out.
    func seed(
        shown: [ScreenSlotKey: SpaceID],
        of list: [SpaceID]
    ) -> [ScreenSlotKey: SpaceID] {
        var cells: [ScreenSlotKey: SpaceID] = [:]
        for slot in slots {
            let here = spaces(in: slot, of: list)
            cells[slot] =
                shown[slot].flatMap { here.contains($0) ? $0 : nil }
                ?? here.first
        }
        return cells
    }
}

/// The Lineups card's draft (#3821 ruling 8). Every write goes
/// through `Lineup`'s own mutators, which keep one cell per Space
/// and the focus on a cell.
extension SettingsModel {
    /// What the card lists: the draft's lineups, or under a
    /// Lua-managed config the live ones, read-only (ruling 15).
    var listedLineups: [Lineup] {
        guiManaged ? config.lineups : core.lineups.effective
    }

    var lineupPlaces: LineupPlaces {
        let order = screenOrder
        let main = mainDisplay.flatMap { display in
            order.slot(
                of: ScreenAreaKey(
                    fingerprint: display.fingerprint,
                    areaID: 0
                )
            )
        }
        var slotOf: [SpaceID: ScreenSlotKey] = [:]
        for (space, place) in resolutions() {
            switch place {
            case .pinned(let key):
                slotOf[space] = order.slot(of: ScreenAreaKey(parsing: key))
            case .main:
                slotOf[space] = main
            }
        }
        return LineupPlaces(
            count: order.count,
            slots: areaKeys.compactMap {
                order.slot(of: ScreenAreaKey(parsing: $0))
            },
            slotOf: slotOf
        )
    }

    /// The Space each connected area shows now, under the draft's
    /// name for it.
    private var shownInAreas: [ScreenSlotKey: SpaceID] {
        var shown: [ScreenSlotKey: SpaceID] = [:]
        for display in displays {
            for area in ScreensFamilyRows.areas(of: display, in: draftSplits) {
                guard
                    let slot = screenOrder.slot(
                        of: ScreenAreaKey(parsing: area.key)
                    ),
                    let space = showingSpace(
                        inArea: area.key,
                        on: display.id
                    )
                else { continue }
                shown[slot] = screenNumbering.renamedSpaces[space] ?? space
            }
        }
        return shown
    }

    /// Adds a lineup of what the screens show now, under the first
    /// free numbered name.
    func addLineup() {
        let places = lineupPlaces
        let name = Self.freeLineupName(among: config.lineups)
        guard
            let lineup = Lineup(
                name: name,
                count: places.count,
                cells: places.seed(shown: shownInAreas, of: config.spaces)
            )
        else { return }
        config.lineups.append(lineup)
    }

    static func freeLineupName(among lineups: [Lineup]) -> String {
        for number in 1... {
            let name = L("lineups.default_name", "Lineup %1$d", number)
            if lineups.named(name) == nil { return name }
        }
        return ""
    }

    /// Renames a lineup with its shortcuts and gestures through
    /// Core's one door, and the checklist picks its chords carry.
    @discardableResult
    func renameLineup(from old: String, to new: String) -> Bool {
        guard config.renameLineup(from: old, to: new) else { return false }
        rekeyPicks(
            from: LineupLuaArg.focus(old),
            to: LineupLuaArg.focus(new)
        )
        return true
    }

    /// Edits the lineup named `name` in place; its name is
    /// `renameLineup`'s.
    func editLineup(_ name: String, _ change: (inout Lineup) -> Void) {
        guard let at = config.lineups.firstIndex(where: { $0.name == name })
        else { return }
        change(&config.lineups[at])
        config.lineups[at].name = name
    }

    func deleteLineup(_ name: String) {
        config.lineups.removeAll { $0.name == name }
    }

    /// The index `name` swaps with `delta` places on among the
    /// lineups of its screen count, the order Next and Previous walk.
    private func lineupSwap(_ name: String, by delta: Int) -> (Int, Int)? {
        let list = config.lineups
        guard let from = list.firstIndex(where: { $0.name == name }) else {
            return nil
        }
        let peers = list.indices.filter { list[$0].count == list[from].count }
        guard let at = peers.firstIndex(of: from),
            peers.indices.contains(at + delta)
        else { return nil }
        return (from, peers[at + delta])
    }

    func canMoveLineup(_ name: String, by delta: Int) -> Bool {
        lineupSwap(name, by: delta) != nil
    }

    func moveLineup(_ name: String, by delta: Int) {
        guard let (from, to) = lineupSwap(name, by: delta) else { return }
        config.lineups.swapAt(from, to)
    }

    /// The ↺ of a lineup's diff row: a rename goes back with its
    /// shortcuts, a deleted lineup returns in its place, an added one
    /// leaves, and a row naming none takes the baseline's order.
    func revertLineup(_ name: String?) {
        let clean = cleanConfig.lineups(followingSpacesOf: config)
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
        let stored = config.lineups.renames(since: clean)[name] ?? name
        guard let saved = clean.named(stored) else {
            deleteLineup(name)
            return
        }
        if stored != name { renameLineup(from: name, to: stored) }
        if config.lineups.named(stored) != nil {
            editLineup(stored) { $0 = saved }
        } else {
            let at = clean.firstIndex { $0.name == stored } ?? 0
            config.lineups.insert(saved, at: min(at, config.lineups.count))
        }
    }
}

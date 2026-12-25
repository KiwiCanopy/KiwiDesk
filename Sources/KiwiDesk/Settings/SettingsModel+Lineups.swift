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
    /// The screen counts the listed lineups' profile has a setup
    /// for (#3867); nil with no saved profile to judge by.
    let knownCounts: Set<Int>?

    /// Whether `count` is one of `knownCounts`, true where nil.
    func knows(count: Int) -> Bool {
        knownCounts?.contains(count) ?? true
    }

    /// The draft's Spaces living in `slot`, in list order.
    func spaces(in slot: ScreenSlotKey, of list: [SpaceID]) -> [SpaceID] {
        list.filter { slotOf[$0] == slot }
    }

    /// `lineup` as these places show it.
    func reading(_ lineup: Lineup) -> LineupReading {
        LineupReading(
            lineup: lineup,
            connectedCount: count,
            knows: knows(count:),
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
        guiManaged ? config.lineups : core.lineups.configured
    }

    /// The lineups a shortcut can show: the listed ones, and those a
    /// `define_lineup` of this session adds, which work under every
    /// profile (ruling 15).
    var shortcutLineups: [Lineup] {
        let listed = listedLineups
        return listed
            + core.lineups.defined.filter { listed.named($0.name) == nil }
    }

    /// Why the connected screens can show no lineup in the draft, nil
    /// where they can; whether a profile is live is KiwiHub's to say.
    /// Lighter than `lineupPlaces`, which resolves every Space.
    var lineupAreaRefusal: NewLineupRefusal? {
        .over(areas: connectedSlots.count, screens: screenOrder.count)
    }

    private var connectedSlots: [ScreenSlotKey] {
        let order = screenOrder
        return areaKeys.compactMap {
            order.slot(of: ScreenAreaKey(parsing: $0))
        }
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
            slots: connectedSlots,
            slotOf: slotOf,
            knownCounts: lineupProfileCounts
        )
    }

    /// The counts of the profile whose lineups the card lists: the
    /// edit target's stored profile, or under Lua the live one's
    /// (#3867).
    var lineupProfileCounts: Set<Int>? {
        let name = guiManaged ? editingProfile ?? activeProfile : activeProfile
        return profiles.summaries.first { $0.name == name }?.counts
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
                shown[slot] = draftLog.spaces.names[space] ?? space
            }
        }
        return shown
    }

    /// What a kept temporary lineup's name must be free among: the
    /// draft of the live profile, none while another is edited.
    var liveDraftLineups: [Lineup] {
        target == .live ? config.lineups : []
    }

    /// Adds a lineup of what the screens show now, under the first
    /// free number, `init.lua`'s lineups counted.
    func addLineup() {
        let places = lineupPlaces
        let name = KiwiCore.freeLineupName(
            among: config.lineups + core.lineups.defined
        )
        guard
            let lineup = Lineup(
                name: name,
                count: places.count,
                cells: places.seed(shown: shownInAreas, of: config.spaces)
            )
        else { return }
        config.lineups.append(lineup)
    }

    /// Renames a lineup with its shortcuts and gestures through
    /// Core's one door, and the checklist picks its chords carry.
    @discardableResult
    func renameLineup(from old: String, to new: String) -> Bool {
        guard config.renameLineup(from: old, to: new) else { return false }
        draftLog.lineups.log(from: old, to: new)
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
}

import Foundation

/// The current lineup and the `lineup_change` event (#3821 rulings
/// 12, 13, 18). Every arrival that shows a Space reaches a retile
/// or a switch's tail, which both settle here, so a lineup shown
/// or broken by any door — a lineup verb, a key, a swipe, a click —
/// moves the trail and fires the event once.
extension KiwiCore {
    /// The lineup trail, kept beside the Space trails.
    var lineupHistory: LineupHistory {
        get { spaceHistory.lineups }
        set { spaceHistory.lineups = newValue }
    }

    /// The current lineup's reading: among the fully shown, the one
    /// a lineup verb showed last, else the first in definition
    /// order (ruling 12); nil where none is fully shown.
    func currentLineup(
        in readings: [LineupReading]
    ) -> LineupReading? {
        let fully = readings.filter(\.fullyShown)
        let name = lineupHistory.pick(among: fully.map(\.lineup.name))
        return fully.first { $0.lineup.name == name }
    }

    /// Re-reads the current lineup, and where it changed, leaves the
    /// old one on the trail and fires `lineup_change`.
    /// Stands down while a switch holds it for its `space_change`
    /// and while a config load declares its lineups one at a time;
    /// the switch's tail and `loadConfig` settle after each.
    func settleLineup() {
        if configLoading || spaceHistory.lineupSettleHeld { return }
        if lineups.effective.isEmpty, lineupHistory.current == nil {
            lineupHistory.keep(only: [])
            return
        }
        // A held retile may have drawn the cells before (#4230).
        if followTemporaryLineups() { updateBars() }
        let current = currentLineup(in: lineupReadings)
        let changed = lineupHistory.settle(
            current: current?.lineup.name,
            cells: current?.cellMap ?? [:]
        )
        lineupHistory.keep(only: Set(lineups.effective.map(\.name)))
        guard changed else { return }
        emitLineupChange(current)
    }

    /// Re-slots the temporary lineups' cells to where their Spaces
    /// lay out now (#4234). Read on each settle, since a renumber, a
    /// merge and a move each change it through another door. Answers
    /// whether any cell changed.
    @discardableResult
    func followTemporaryLineups() -> Bool {
        let before = lineups.temporary
        guard !before.isEmpty else { return false }
        lineups.followSpaces(count: liveScreenOrder.count, liveSlot(of:))
        return lineups.temporary != before
    }

    /// Runs `body` with the lineup settle held, so `lineup_change`
    /// follows `space_change` (#3821). Whoever holds settles at its
    /// tail: through `emitSpaceChange`, or itself where it emits
    /// none (#3845). Nests: an inner hold keeps the outer.
    func holdingLineupSettle(_ body: () -> Void) {
        let wasHeld = spaceHistory.lineupSettleHeld
        spaceHistory.lineupSettleHeld = true
        defer { spaceHistory.lineupSettleHeld = wasHeld }
        body()
    }

    /// `lineup_change {name, cells, space_id}`: the current lineup's
    /// name and cells, null and empty where none is, and the focused
    /// Space, as `space_change` names it.
    func emitLineupChange(_ current: LineupReading?) {
        let name = current?.lineup.name
        let cells = current?.cellMap ?? [:]
        let space = state.workspaces.activeSpace
        bus.emit(
            .lineupChange,
            data: .object([
                "name": name.map(JSONValue.string) ?? .null,
                "cells": .object(cells.mapValues(JSONValue.string)),
                "space_id": space.map { .string($0.raw) } ?? .null,
            ]),
            luaArgs: [
                name.map(LuaValue.string) ?? .none,
                .table(cells.mapValues(LuaValue.string)),
                .string(space?.raw ?? ""),
            ]
        )
    }
}

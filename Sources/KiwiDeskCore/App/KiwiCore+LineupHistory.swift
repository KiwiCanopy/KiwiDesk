import Foundation

/// The current lineup and the `lineup_change` event (#3821 rulings
/// 12, 13, 18). Every arrival that shows a Space reaches a retile
/// or `emitSpaceChange`, which both settle here, so a lineup shown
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
    func settleLineup() {
        if lineups.effective.isEmpty, lineupHistory.current == nil {
            return
        }
        let current = currentLineup(in: lineupReadings)
        guard lineupHistory.settle(current: current?.lineup.name)
        else { return }
        emitLineupChange(current)
    }

    /// `lineup_change {name, cells, space_id}`: the current lineup's
    /// name and cells, null and empty where none is, and the focused
    /// Space, as `space_change` names it.
    func emitLineupChange(_ current: LineupReading?) {
        let name = current?.lineup.name
        let cells = current?.cells ?? []
        let space = state.workspaces.activeSpace
        bus.emit(
            .lineupChange,
            data: .object([
                "name": name.map(JSONValue.string) ?? .null,
                "cells": current?.cellsJSON ?? .object([:]),
                "space_id": space.map { .string($0.raw) } ?? .null,
            ]),
            luaArgs: [
                name.map(LuaValue.string) ?? .none,
                .table(
                    Dictionary(
                        uniqueKeysWithValues: cells.map {
                            ($0.slot.description, .string($0.space.raw))
                        }
                    )
                ),
                .string(space?.raw ?? ""),
            ]
        )
    }
}

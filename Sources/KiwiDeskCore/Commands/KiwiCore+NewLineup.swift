import Foundation

/// `new_lineup` (#4234): one new temporary Space in each area, shown
/// together as a temporary lineup. The Spaces live as any temporary
/// Space does (#1790) and the lineup goes with the last of them.
extension KiwiCore {
    static let newLineupCommand = "new_lineup"

    /// "Temp", then "Temp 2" (owner, #4234).
    static func temporaryLineupName(_ number: Int) -> String {
        number < 2
            ? L("lineups.temporary_name", "Temp")
            : L("lineups.temporary_name.numbered", "Temp %1$d", number)
    }

    /// Installs a profile's or the config's lineups as the live
    /// stored list: the apply doors' one way in.
    func installLineups(_ list: [Lineup]) {
        followRenames(
            lineups.install(stored: list) { Self.temporaryLineupName($0) }
        )
    }

    /// `define_lineup`'s way in: a temporary lineup yields its name.
    func declareLineup(_ lineup: Lineup) {
        followRenames(
            lineups.declare(lineup) { Self.temporaryLineupName($0) }
        )
    }

    /// The trails keep naming a renamed lineup.
    func followRenames(_ renames: [LineupRename]) {
        for rename in renames {
            lineupHistory.rename(rename.from, to: rename.to)
            spaceHistory.lastSwitch.renameLineup(
                rename.from,
                to: rename.to
            )
        }
    }

    /// Why a new lineup cannot be made now, nil where it can.
    public var newLineupRefusal: NewLineupRefusal? {
        if configLoading { return .configLoading }
        if liveHome == nil { return .noArrangement }
        return .over(
            areas: newLineupAreas.count,
            screens: state.workspaces.allDisplays.count
        )
    }

    /// Makes the Spaces with no retile between them, so nothing
    /// retires an empty one before the lineup shows, then shows all
    /// in `focus_lineup`'s one pass: the focus stays in its area.
    func newLineup() -> CommandResponse {
        if let refusal = newLineupRefusal {
            return .fail(refusal.description)
        }
        var cells: [ScreenSlotKey: SpaceID] = [:]
        for area in newLineupAreas {
            // Each next to the Space its area shows (#4530).
            let space = makeSpace(
                in: area,
                beside: state.workspaces.activeSpace(on: area)
            )
            if let slot = liveSlot(of: space) { cells[slot] = space }
        }
        let name = lineups.freeTemporaryName {
            Self.temporaryLineupName($0)
        }
        guard
            let lineup = Lineup(
                name: name,
                count: liveScreenOrder.count,
                cells: cells
            )
        else { return .fail("not a lineup") }
        lineups.addTemporary(lineup)
        let shown = focusLineup(named: name)
        guard shown.isSuccess,
            let reading = lineupReadings.first(where: {
                $0.lineup.name == name
            })
        else { return shown }
        return .ok(
            .object(["name": .string(name), "cells": reading.cellsJSON])
        )
    }

    /// Every area a lineup can name, each slot once. The focused area
    /// leads, so of two screens no slot tells apart it takes the
    /// Space.
    private var newLineupAreas: [PlacementID] {
        let ws = state.workspaces
        let here = ws.activeSpace.flatMap { ws.placement(of: $0) }
        let all = ws.allDisplays.flatMap { ws.placements(of: $0.id) }
        var seen: Set<ScreenSlotKey> = []
        return (all.filter { $0.id == here } + all.filter { $0.id != here })
            .filter { area in
                liveScreenOrder.slot(of: area.key)
                    .map { seen.insert($0).inserted } ?? false
            }
            .map(\.id)
    }
}

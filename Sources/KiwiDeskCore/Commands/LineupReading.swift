import Foundation

/// One lineup as the connected screens show it (#3821 rulings 3,
/// 12). A cell is live while its Space lays out in the cell's own
/// slot; a dead cell does nothing, and reports where its Space is
/// now. Structure only: the GUI greys and words it.
public struct LineupReading: Equatable, Sendable {
    public struct Cell: Equatable, Sendable {
        public let slot: ScreenSlotKey
        public let space: SpaceID
        /// Where `space` lays out now, nil for no screen.
        public let spaceSlot: ScreenSlotKey?
        public let shown: Bool
        public var live: Bool { spaceSlot == slot }
    }

    public let lineup: Lineup
    /// Whether the lineup is for the connected screen count.
    public let offered: Bool
    /// Whether the profile judged against holds a screen setup with
    /// the lineup's count (#3867): a mark, never a refusal, and no
    /// gate on showing; the count gate is `offered`.
    public let knownCount: Bool
    /// Whether `new_lineup` made it (#4234).
    public let temporary: Bool
    /// Every cell, in slot order.
    public let cells: [Cell]

    public init(
        lineup: Lineup,
        connectedCount: Int,
        knows: (Int) -> Bool,
        slot: (SpaceID) -> ScreenSlotKey?,
        shown: (SpaceID) -> Bool,
        temporary: Bool = false
    ) {
        self.lineup = lineup
        self.temporary = temporary
        offered = lineup.count == connectedCount
        knownCount = knows(lineup.count)
        cells = lineup.cells.sorted { $0.key < $1.key }.map {
            Cell(
                slot: $0.key,
                space: $0.value,
                spaceSlot: slot($0.value),
                shown: shown($0.value)
            )
        }
    }

    /// The cells whose Space lays out in their own slot.
    public var liveCells: [Cell] { cells.filter(\.live) }

    /// Offered, with a live cell: what a lineup verb can show.
    public var showable: Bool { offered && !liveCells.isEmpty }

    /// Offered, with a live cell, and every live cell shown.
    public var fullyShown: Bool {
        offered && !liveCells.isEmpty && liveCells.allSatisfy(\.shown)
    }

    /// Some live cell shown, but not every one.
    public var partlyShown: Bool {
        offered && liveCells.contains(where: \.shown) && !fullyShown
    }

    /// The slot-to-Space map `get_state` and `lineup_change` carry
    /// (#3821 ruling 18), every cell's slot key to its Space.
    public var cellsJSON: JSONValue {
        .object(cellMap.mapValues(JSONValue.string))
    }

    /// Each cell's slot key and Space id, the one map `cellsJSON`
    /// and `lineup_change`'s Lua table both read.
    public var cellMap: [String: String] {
        Dictionary(
            uniqueKeysWithValues: cells.map {
                ($0.slot.description, $0.space.raw)
            }
        )
    }

    /// The reply `get_state` carries.
    public var json: JSONValue {
        .object([
            "name": .string(lineup.name),
            "icon": lineup.icon.map(JSONValue.string) ?? .null,
            "screen_count": .number(Double(lineup.count)),
            "offered": .bool(offered),
            "known_count": .bool(knownCount),
            "temporary": .bool(temporary),
            "fully_shown": .bool(fullyShown),
            "partly_shown": .bool(partlyShown),
            // Each cell's reading beside the map.
            "cells": cellsJSON,
            "focus": lineup.focus.map { .string($0.description) } ?? .null,
            "cell_states": .array(
                cells.map { cell in
                    .object([
                        "slot": .string(cell.slot.description),
                        "space_id": .string(cell.space.raw),
                        "space_slot": cell.spaceSlot.map {
                            .string($0.description)
                        } ?? .null,
                        "live": .bool(cell.live),
                        "shown": .bool(cell.shown),
                    ])
                }
            ),
        ])
    }
}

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
    /// Every cell, in slot order.
    public let cells: [Cell]

    public init(
        lineup: Lineup,
        connectedCount: Int,
        slot: (SpaceID) -> ScreenSlotKey?,
        shown: (SpaceID) -> Bool
    ) {
        self.lineup = lineup
        offered = lineup.count == connectedCount
        cells = lineup.cells.sorted { $0.key < $1.key }.map {
            Cell(
                slot: $0.key,
                space: $0.value,
                spaceSlot: slot($0.value),
                shown: shown($0.value)
            )
        }
    }

    private var liveCells: [Cell] { cells.filter(\.live) }

    /// Offered, with a live cell, and every live cell shown.
    public var fullyShown: Bool {
        offered && !liveCells.isEmpty && liveCells.allSatisfy(\.shown)
    }

    /// Some live cell shown, but not every one.
    public var partlyShown: Bool {
        offered && liveCells.contains(where: \.shown) && !fullyShown
    }

    /// The reply `get_state` carries.
    public var json: JSONValue {
        .object([
            "name": .string(lineup.name),
            "icon": lineup.icon.map(JSONValue.string) ?? .null,
            "screen_count": .number(Double(lineup.count)),
            "offered": .bool(offered),
            "fully_shown": .bool(fullyShown),
            "partly_shown": .bool(partlyShown),
            // The slot-to-Space map `lineup_change` carries too
            // (#3821 ruling 18); each cell's reading beside it.
            "cells": .object(
                Dictionary(
                    uniqueKeysWithValues: cells.map {
                        ($0.slot.description, .string($0.space.raw))
                    }
                )
            ),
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

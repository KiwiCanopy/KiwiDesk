import Foundation

/// `move_to_space_and_follow_lineup` (#4472): the window goes into a
/// Space and a lineup holding it shows, in the one switch a follow
/// makes. The focus lands on the window, never on the lineup's own
/// focus cell.
extension KiwiCore {
    nonisolated static let moveFollowingLineupCommand =
        "move_to_space_and_follow_lineup"

    /// The lineup a move into `space` shows: the one named `name`,
    /// else the current one, else the one left most recently, else
    /// the first in the list. Each only where it is for these screens
    /// and `space` lays out in its own cell. The command and KiwiHub
    /// both ask here; a caller settles before it takes `readings`.
    func lineup(
        holding space: SpaceID,
        named name: String? = nil,
        in readings: [LineupReading]
    ) -> LineupReading? {
        let fitting = readings.filter { $0.shows(space) }
        if let name { return fitting.first { $0.lineup.name == name } }
        let current = currentLineup(in: readings)?.lineup.name
        if let shown = fitting.first(where: { $0.lineup.name == current }) {
            return shown
        }
        let left = lineupHistory.last { name in
            fitting.contains { $0.lineup.name == name }
        }
        return fitting.first { $0.lineup.name == left } ?? fitting.first
    }

    func moveFollowingLineup(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard let raw = args.first?.stringValue else {
            return .fail("expected space id")
        }
        var name: String?
        if args.count > 1, args[1] != .null {
            guard let given = args[1].stringValue else {
                return .fail("expected a lineup name")
            }
            // As `move_to_desktop` takes its Space, so the CLI can
            // name a window alone.
            name = given.isEmpty ? nil : given
        }
        let window: WindowID
        switch commandTarget(command, args) {
        case .refused(let response): return response
        case .window(let id): window = id
        }
        let space = SpaceID(raw)
        settleLineup()
        let readings = lineupReadings
        guard let reading = lineup(holding: space, named: name, in: readings)
        else {
            return .fail(Self.lineupMoveProblem(naming: name, in: readings))
        }
        return moveToSpace(
            window,
            space,
            follow: true,
            showing: reading.lineup.name
        )
    }

    /// Why no lineup answers the move. English, like every CLI/IPC
    /// error (#96).
    private static func lineupMoveProblem(
        naming name: String?,
        in readings: [LineupReading]
    ) -> String {
        guard let name else {
            return "A window follows a lineup only into a Space that is "
                + "in a lineup for these screens"
        }
        guard let reading = readings.first(where: { $0.lineup.name == name })
        else { return "no lineup named \(name)" }
        return reading.offered
            ? "A window follows a lineup only into a Space the lineup "
                + "holds in that Space's own area"
            : otherScreenCount(reading.lineup)
    }

    /// The Spaces the lineup named `name` shows now: read after a
    /// move's filing, which may have changed what its cells reach.
    func liveLineupSpaces(_ name: String) -> [SpaceID] {
        lineupReadings.first { $0.lineup.name == name }?
            .liveCells.map(\.space) ?? []
    }
}

extension LineupReading {
    /// Whether showing the lineup puts `space` on a screen.
    func shows(_ space: SpaceID) -> Bool {
        offered && liveCells.contains { $0.space == space }
    }
}

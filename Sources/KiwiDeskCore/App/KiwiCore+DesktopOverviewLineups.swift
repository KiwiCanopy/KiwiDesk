import Foundation

/// The lineups KiwiHub's Desktop overview lists and shows (#4229).
extension KiwiCore {
    /// The lineups for the connected screen count as the overview
    /// draws them, from the one reading `get_state` reports.
    var overviewLineups: [DesktopOverview.Lineup] {
        let readings = lineupReadings
        let current = currentLineup(in: readings)?.lineup.name
        return readings.filter(\.offered).map { reading in
            DesktopOverview.Lineup(
                name: reading.lineup.name,
                isCurrent: reading.lineup.name == current,
                spaces: reading.liveCells.map(\.space),
                block: Self.overviewBlock(reading),
                isTemporary: reading.temporary
            )
        }
    }

    /// Why `focus_lineup` would refuse the lineup now, each of its
    /// own refusals apart (#3033).
    public func overviewLineupBlock(
        _ name: String
    ) -> DesktopOverview.LineupBlock? {
        lineupReadings.first { $0.lineup.name == name }
            .map(Self.overviewBlock) ?? .gone
    }

    /// The app the lineup named `name` would leave in front, asked
    /// before it shows.
    public func overviewLandingPid(lineup name: String) -> pid_t? {
        lineupReadings.first { $0.lineup.name == name && $0.showable }
            .flatMap { jumpHereFocus(in: lineupFocus(of: $0)) }
            .flatMap { state.windows[$0]?.pid }
    }

    /// Shows the lineup named `name`; whether the verb did.
    @discardableResult
    public func overviewShow(lineup name: String) -> Bool {
        overviewSend(Self.focusLineupCommand, [.string(name)])
    }

    private static func overviewBlock(
        _ reading: LineupReading
    ) -> DesktopOverview.LineupBlock? {
        guard reading.offered else { return .otherScreenCount }
        return reading.showable ? nil : .noSpace
    }
}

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
                block: Self.overviewBlock(reading)
            )
        }
    }

    /// Why `focus_lineup` would refuse the lineup now; one gone
    /// since the overview read it, or for another screen count now,
    /// has no Space to show.
    public func overviewLineupBlock(
        _ name: String
    ) -> DesktopOverview.LineupBlock? {
        lineupReadings.first { $0.lineup.name == name }
            .map(Self.overviewBlock) ?? .noSpace
    }

    /// Shows the lineup named `name`; whether the verb did.
    @discardableResult
    public func overviewShow(lineup name: String) -> Bool {
        overviewSend(Self.focusLineupCommand, [.string(name)])
    }

    private static func overviewBlock(
        _ reading: LineupReading
    ) -> DesktopOverview.LineupBlock? {
        reading.showable ? nil : .noSpace
    }
}

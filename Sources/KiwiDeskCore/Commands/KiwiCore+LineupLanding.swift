import Foundation

/// `focus_space_and_show_lineup` (#4528): one switch to a Space that
/// shows a lineup holding it too. The focus lands in that Space,
/// never on the lineup's own focus cell.
extension KiwiCore {
    nonisolated static let focusSpaceShowingLineupCommand =
        "focus_space_and_show_lineup"

    func focusSpaceShowingLineup(_ args: [JSONValue]) -> CommandResponse {
        guard let raw = args.first?.stringValue, !raw.isEmpty else {
            return .fail("expected space id")
        }
        var name: String?
        if args.count > 1, args[1] != .null {
            guard let given = args[1].stringValue else {
                return .fail("expected a lineup name")
            }
            name = given.isEmpty ? nil : given
        }
        let space = SpaceID(raw)
        settleLineup()
        let readings = lineupReadings
        guard let reading = lineup(holding: space, named: name, in: readings)
        else {
            return .fail(Self.lineupLandingProblem(naming: name, in: readings))
        }
        return focusLineup(named: reading.lineup.name, landingOn: space)
    }

    /// Why no lineup lands on the Space. English, like every CLI/IPC
    /// error (#96).
    private static func lineupLandingProblem(
        naming name: String?,
        in readings: [LineupReading]
    ) -> String {
        guard let name else {
            return "No lineup for these screens holds that Space"
        }
        guard let reading = readings.first(where: { $0.lineup.name == name })
        else { return "no lineup named \(name)" }
        return reading.offered
            ? "The lineup does not hold that Space in its own area"
            : otherScreenCount(reading.lineup)
    }
}

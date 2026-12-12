import Foundation

/// Lineups (#3821 phase 2a): the Lua and CLI declarations and the
/// live reading `get_state` reports.
extension KiwiCore {
    static let defineLineupCommand = "define_lineup"
    static let deleteLineupCommand = "delete_lineup"

    /// What a Save writes under `lineups`: the stored list, never a
    /// session declaration (ruling 15); nil where none is.
    var capturedLineups: [Lineup]? {
        lineups.stored.isEmpty ? nil : lineups.stored
    }

    /// `define_lineup(name, cells, opts?)` adds a lineup or replaces
    /// the one of its name; `delete_lineup(name)` removes one. Both
    /// last the session: a config load declares them anew.
    func lineupCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard let name = args.first?.stringValue, !name.isEmpty else {
            return .fail("expected a lineup name")
        }
        if command == Self.deleteLineupCommand {
            guard lineups.delete(name) else {
                return .fail("no lineup named \(name)")
            }
            settleLineup()
            return .ok()
        }
        switch Self.parseLineup(name: name, Array(args.dropFirst())) {
        case .failure(let problem):
            return .fail(problem.message)
        case .success(let lineup):
            lineups.define(lineup)
            settleLineup()
            return .ok()
        }
    }

    struct LineupProblem: Error { let message: String }

    /// A table as Lua hands it, or the CLI's JSON object string.
    private static func tableArg(_ value: JSONValue?) -> [String: JSONValue]? {
        switch value {
        case .object(let table)?: return table
        case .string(let json)?:
            guard
                case .object(let table)? = try? JSONDecoder().decode(
                    JSONValue.self,
                    from: Data(json.utf8)
                )
            else { return nil }
            return table
        default: return nil
        }
    }

    /// A lineup from Lua's `{["2/1"] = "1", ["2/2#1"] = "4"}` and an
    /// optional `{icon = …, focus = "2/2#1"}`: full slot keys, one
    /// screen count.
    static func parseLineup(
        name: String,
        _ args: [JSONValue]
    ) -> Result<Lineup, LineupProblem> {
        func fail(_ message: String) -> Result<Lineup, LineupProblem> {
            .failure(LineupProblem(message: message))
        }
        guard let table = tableArg(args.first), !table.isEmpty else {
            return fail("expected a table of cells")
        }
        var cells: [ScreenSlotKey: SpaceID] = [:]
        for (raw, value) in table.sorted(by: { $0.key < $1.key }) {
            guard let slot = ScreenSlotKey(parsing: raw) else {
                return fail("not a cell: \(raw)")
            }
            guard let space = value.stringValue, !space.isEmpty else {
                return fail("expected a Space for \(raw)")
            }
            cells[slot] = SpaceID(space)
        }
        var icon: String?
        var focus: ScreenSlotKey?
        if args.count > 1 {
            guard let opts = tableArg(args[1]) else {
                return fail("expected an options table")
            }
            for (key, value) in opts {
                switch key {
                case "icon":
                    guard let symbol = value.stringValue else {
                        return fail("expected a symbol name for icon")
                    }
                    icon = symbol
                case "focus":
                    guard let raw = value.stringValue,
                        let slot = ScreenSlotKey(parsing: raw)
                    else { return fail("expected a cell for focus") }
                    focus = slot
                default:
                    return fail("not an option: \(key)")
                }
            }
        }
        let count = cells.keys.map(\.count).min() ?? 0
        if let problem = Lineup.problem(
            name: name,
            count: count,
            cells: cells,
            focus: focus
        ) {
            return fail(problem)
        }
        guard
            let lineup = Lineup(
                name: name,
                icon: icon,
                count: count,
                cells: cells,
                focus: focus
            )
        else { return fail("not a lineup") }
        return .success(lineup)
    }

    /// The slot `space` lays out in on the connected screens, as the
    /// live order numbers it; nil for a Space with no screen.
    func liveSlot(of space: SpaceID) -> ScreenSlotKey? {
        guard let placement = state.workspaces.placement(of: space)
        else { return nil }
        let key =
            state.workspaces[placement: placement]?.key
            ?? screenFingerprint(of: placement.display).map {
                ScreenAreaKey(fingerprint: $0, areaID: 0)
            }
        return key.flatMap { liveScreenOrder.slot(of: $0) }
    }

    /// Every live lineup as the connected screens show it.
    var lineupReadings: [LineupReading] {
        let shown = state.workspaces.visibleSpaces
        return lineups.effective.map { lineup in
            LineupReading(
                lineup: lineup,
                connectedCount: liveScreenOrder.count,
                knows: liveProfileKnows(count:),
                slot: liveSlot(of:),
                shown: shown.contains
            )
        }
    }

    /// Whether the live profile holds a screen setup of `count`
    /// screens; true with none live, which has nothing to judge by.
    func liveProfileKnows(count: Int) -> Bool {
        profiles.currentScreenCounts?.contains(count) ?? true
    }

    /// `get_state`'s `lineups`, in definition order.
    var lineupsJSON: JSONValue {
        .array(lineupReadings.map(\.json))
    }

    /// `get_state`'s `current_lineup`, as `currentLineup(in:)`
    /// picks it; null where none is fully shown.
    var currentLineupJSON: JSONValue {
        currentLineup(in: lineupReadings)
            .map { .string($0.lineup.name) } ?? .null
    }
}

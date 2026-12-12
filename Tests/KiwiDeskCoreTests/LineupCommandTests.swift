import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `define_lineup` / `delete_lineup` and the live reading
/// `get_state` and `list_monitors` report (#3821 rulings 3, 12, 15,
/// 19).
@Suite("Lineup commands (#3821)")
@MainActor
struct LineupCommandTests {
    /// One screen split side by side: Spaces 1 and 4 left, 2 and 3
    /// right; 1 shown left, 2 shown right.
    private func makeCore() -> (KiwiCore, [PlacementID]) {
        let core = makeTestCore()
        let size = CGSize(width: 3440, height: 1440)
        let display = Display(
            id: DisplayID(7),
            name: "Wide",
            frame: CGRect(origin: .zero, size: size)
        )
        let split = ScreenSplit.whole(
            width: Int(size.width),
            height: Int(size.height)
        ).splitting(0, .sideBySide)
        core.state.workspaces.setAreaSplits(
            split.map { [display.fingerprint: $0] } ?? [:]
        )
        core.state.workspaces.upsertDisplay(display)
        let areas = core.state.workspaces.placements(of: display.id)
            .map(\.id)
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0)]
        where areas.count > area {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        if areas.count > 1 {
            core.state.workspaces.show(SpaceID(2), on: areas[1])
        }
        return (core, areas)
    }

    /// The full slot key each area takes, left then right.
    private func slots(_ core: KiwiCore, _ areas: [PlacementID])
        -> [String]
    {
        areas.compactMap { id in
            core.state.workspaces[placement: id].flatMap {
                core.liveScreenOrder.slot(of: $0.key)?.description
            }
        }
    }

    private func define(
        _ core: KiwiCore,
        _ name: String,
        _ cells: [String: String],
        _ opts: [String: JSONValue]? = nil
    ) -> CommandResponse {
        var args: [JSONValue] = [
            .string(name), .object(cells.mapValues { .string($0) }),
        ]
        if let opts { args.append(.object(opts)) }
        return core.execute("define_lineup", args: args)
    }

    private func reading(_ core: KiwiCore) -> [String: JSONValue] {
        guard case .object(let state)? = core.execute("get_state").data
        else { return [:] }
        return state
    }

    @Test("a definition derives its count and keeps the icon")
    func defineDerivesCount() throws {
        let core = makeTestCore()
        let reply = define(
            core,
            "Work",
            ["2/1": "1", "2/2#1": "4"],
            ["icon": .string("briefcase"), "focus": .string("2/2#1")]
        )
        #expect(reply.isSuccess)
        let work = try #require(core.lineups.effective.named("Work"))
        #expect(work.count == 2)
        #expect(work.icon == "briefcase")
        #expect(work.focus?.description == "2/2#1")
        #expect(work.cell(of: SpaceID("4"))?.description == "2/2#1")
        #expect(core.lineups.stored.isEmpty)
        #expect(core.capturedLineups == nil)
    }

    @Test("a malformed definition refuses and changes nothing")
    func defineRefuses() {
        let core = makeTestCore()
        for (cells, opts) in [
            (["2/1": "1", "1/1": "4"], nil),
            (["2/1": "1", "2/2": "1"], nil),
            (["2#1": "1"], nil),
            ([:], nil),
            (["1/1": "1"], ["nope": JSONValue.string("1/1")]),
            (["2/1": "1"], ["focus": JSONValue.string("1")]),
            (["2/1": "1"], ["focus": JSONValue.string("2/2")]),
            (["2/1": "1"], ["focus": JSONValue.string("1/1")]),
            (["2/1": "1"], ["focus": JSONValue.bool(true)]),
        ] as [([String: String], [String: JSONValue]?)] {
            let reply = define(core, "W", cells, opts)
            #expect(!reply.isSuccess, "\(cells)")
        }
        #expect(core.lineups.effective.isEmpty)
    }

    @Test("delete removes a lineup and refuses an unknown name")
    func deleteRemoves() {
        let core = makeTestCore()
        _ = define(core, "Work", ["1/1": "1"])
        let gone = core.execute("delete_lineup", args: [.string("Work")])
        #expect(gone.isSuccess)
        #expect(core.lineups.effective.isEmpty)
        let again = core.execute("delete_lineup", args: [.string("Work")])
        #expect(!again.isSuccess)
    }

    @Test("names are case-sensitive ids")
    func namesAreCaseSensitive() {
        let core = makeTestCore()
        _ = define(core, "Work", ["1/1": "1"])
        _ = define(core, "work", ["1/1": "2"])
        #expect(core.lineups.effective.map(\.name) == ["Work", "work"])
    }

    @Test("get_state reports the fully shown lineup as current")
    func currentIsFullyShown() throws {
        let (core, areas) = makeCore()
        let keys = slots(core, areas)
        try #require(keys.count == 2)
        _ = define(core, "Back", [keys[0]: "4", keys[1]: "3"])
        _ = define(
            core,
            "Front",
            [keys[0]: "1", keys[1]: "2"],
            ["focus": .string(keys[1])]
        )
        let state = reading(core)
        #expect(state["current_lineup"] == .string("Front"))
        guard case .array(let list)? = state["lineups"] else {
            Issue.record("no lineups")
            return
        }
        try #require(list.count == 2)
        guard case .object(let back) = list[0],
            case .object(let front) = list[1]
        else {
            Issue.record("no readings")
            return
        }
        #expect(back["focus"] == .null)
        #expect(front["focus"] == .string(keys[1]))
        #expect(back["fully_shown"] == .bool(false))
        #expect(back["partly_shown"] == .bool(false))
        #expect(back["offered"] == .bool(true))
        #expect(
            back["cells"]
                == .object([keys[0]: .string("4"), keys[1]: .string("3")])
        )
    }

    @Test("a half-shown lineup is partly shown, never current")
    func partlyShown() throws {
        let (core, areas) = makeCore()
        let keys = slots(core, areas)
        try #require(keys.count == 2)
        _ = define(core, "Mixed", [keys[0]: "1", keys[1]: "3"])
        let state = reading(core)
        #expect(state["current_lineup"] == .null)
        guard case .array(let list)? = state["lineups"],
            case .object(let mixed)? = list.first
        else {
            Issue.record("no lineups")
            return
        }
        #expect(mixed["partly_shown"] == .bool(true))
    }

    @Test("a cell whose Space lives elsewhere is dead and reports it")
    func deadCell() throws {
        let (core, areas) = makeCore()
        let keys = slots(core, areas)
        try #require(keys.count == 2)
        // Space 3 lives in the right area, not the left.
        _ = define(core, "Wrong", [keys[0]: "3", keys[1]: "2"])
        let work = try #require(core.lineupReadings.first)
        let dead = try #require(work.cells.first { $0.space == "3" })
        #expect(!dead.live)
        #expect(dead.spaceSlot?.description == keys[1])
        // Its live cell is shown, so the dead one is no obstacle.
        #expect(work.fullyShown)
    }

    @Test("a lineup at another screen count is not offered")
    func otherCountNotOffered() throws {
        let (core, _) = makeCore()
        _ = define(core, "Dock", ["2/1": "1", "2/2": "2"])
        let dock = try #require(core.lineupReadings.first)
        #expect(!dock.offered)
        #expect(!dock.fullyShown)
        #expect(dock.cells.allSatisfy { !$0.live })
    }

    @Test("with no profile live, no count is marked")
    func noProfileMarksNothing() throws {
        let (core, _) = makeCore()
        #expect(define(core, "Nine", ["9/1": "1"]).isSuccess)
        let nine = try #require(core.lineupReadings.first)
        #expect(nine.knownCount)
        guard case .array(let list)? = reading(core)["lineups"],
            case .object(let json)? = list.first
        else {
            Issue.record("no lineups")
            return
        }
        #expect(json["known_count"] == .bool(true))
    }

    @Test("a count the live profile has no setup for is marked")
    func knownCountFromProfile() throws {
        let (core, areas) = makeCore()
        let keys = slots(core, areas)
        try #require(keys.count == 2)
        try core.profiles.save(
            Profile(
                name: "Dual",
                monitorSets: [MonitorSet(monitors: ["A:1x1", "B:1x1"])],
                spaceModes: ["1": .bsp],
                settings: TilingSettings(),
                savedAt: Date(timeIntervalSince1970: 1_780_000_000)
            )
        )
        // Accepted, never refused (#3867 ruling).
        #expect(define(core, "Nine", ["9/1": "1"]).isSuccess)
        _ = define(core, "Dock", ["2/1": "1", "2/2": "2"])
        _ = define(core, "Here", [keys[0]: "1", keys[1]: "2"])
        let byName = Dictionary(
            uniqueKeysWithValues: core.lineupReadings.map {
                ($0.lineup.name, $0)
            }
        )
        #expect(byName["Nine"]?.knownCount == false)
        #expect(byName["Dock"]?.knownCount == true)
        #expect(byName["Dock"]?.offered == false)
        // Offered, yet Dual holds no one-screen setup.
        #expect(byName["Here"]?.offered == true)
        #expect(byName["Here"]?.knownCount == false)
        guard case .array(let list)? = reading(core)["lineups"],
            case .object(let nine)? = list.first
        else {
            Issue.record("no lineups")
            return
        }
        #expect(nine["known_count"] == .bool(false))
    }

    @Test("list_monitors names each area's full slot")
    func monitorsCarrySlot() throws {
        let (core, areas) = makeCore()
        let keys = slots(core, areas)
        try #require(keys.count == 2)
        let areaSlots = core.areasJSON(
            of: try #require(core.state.workspaces.allDisplays.first),
            screen: 1
        )
        guard case .array(let list) = areaSlots else {
            Issue.record("no areas")
            return
        }
        let found = list.compactMap { area -> String? in
            guard case .object(let fields) = area,
                case .string(let slot)? = fields["slot"]
            else { return nil }
            return slot
        }
        #expect(Set(found) == Set(keys))
    }
}

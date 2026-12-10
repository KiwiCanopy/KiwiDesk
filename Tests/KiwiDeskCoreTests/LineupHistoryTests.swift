import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The lineup trail and its verbs (#3821 rulings 11, 13, 18):
/// `focus_lineup_last` returns to the lineup last left, a broken
/// one included; next and previous walk definition order, skipping
/// what cannot show and wrapping unless `focus_wrap` is off; and
/// `lineup_change` fires once per change of the current lineup.
@Suite("Lineup trail and lineup_change (#3821)")
@MainActor
struct LineupHistoryTests {
    /// One screen split side by side: Spaces 1, 4 and 5 left, 2, 3
    /// and 6 right; 1 shown left and focused, 2 right. Project is
    /// 1·2, Mail 4·3, Files 5·6, and Other is for two screens.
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
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0), (5, 0), (6, 1)]
        where areas.count > area {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        if areas.count > 1 {
            core.state.workspaces.show(SpaceID(2), on: areas[1])
        }
        let slots = areas.compactMap { id in
            core.state.workspaces[placement: id].flatMap {
                core.liveScreenOrder.slot(of: $0.key)?.description
            }
        }
        if slots.count == 2 {
            for (name, left, right) in [
                ("Project", "1", "2"), ("Other", "", ""),
                ("Mail", "4", "3"), ("Files", "5", "6"),
            ] {
                let cells: [String: JSONValue] =
                    left.isEmpty
                    ? ["2/1": .string("1")]
                    : [slots[0]: .string(left), slots[1]: .string(right)]
                _ = core.execute(
                    "define_lineup",
                    args: [.string(name), .object(cells)]
                )
            }
        }
        return (core, areas)
    }

    private func run(_ core: KiwiCore, _ command: String) -> String? {
        let reply = core.execute(command)
        return reply.isSuccess ? core.lineupHistory.current : reply.error
    }

    @Test("last returns to the lineup shown before, and toggles")
    func lastToggles() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        #expect(core.lineupHistory.current == "Project")
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        #expect(run(core, "focus_lineup_last") == "Project")
        #expect(run(core, "focus_lineup_last") == "Mail")
    }

    @Test("after one area changed by hand, last restores the lineup")
    func lastRestoresTheBrokenLineup() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        // Ruling 13's swipe: the right area alone changes.
        _ = core.execute("focus_space", args: [.string("6")])
        #expect(core.lineupHistory.current == nil)
        #expect(run(core, "focus_lineup_last") == "Mail")
        let ws = core.state.workspaces
        #expect(ws.activeSpace(on: areas[0]) == SpaceID(4))
        #expect(ws.activeSpace(on: areas[1]) == SpaceID(3))
    }

    @Test("next and previous skip another count and wrap")
    func orderStepsAndWraps() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        #expect(run(core, "focus_lineup_next") == "Mail")
        #expect(run(core, "focus_lineup_next") == "Files")
        #expect(run(core, "focus_lineup_next") == "Project")
        #expect(run(core, "focus_lineup_previous") == "Files")
    }

    @Test("with focus_wrap off, the order stops at its ends")
    func wrapOffStops() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        core.focusWrap.base = .off
        #expect(
            run(core, "focus_lineup_previous")
                == "no previous lineup to show"
        )
        _ = core.execute("focus_lineup", args: [.string("Files")])
        #expect(run(core, "focus_lineup_next") == "no next lineup to show")
        #expect(core.lineupHistory.current == "Files")
    }

    @Test("lineup_change fires on a change of the current lineup")
    func changeEvent() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        var events: [JSONValue] = []
        core.bus.addSink { event, data in
            if event == .lineupChange { events.append(data) }
        }
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        try #require(events.count == 1)
        guard case .object(let mail) = events[0] else {
            Issue.record("not an object")
            return
        }
        #expect(mail["name"] == .string("Mail"))
        #expect(mail["space_id"] == .string("4"))
        guard case .object(let cells)? = mail["cells"] else {
            Issue.record("no cells")
            return
        }
        #expect(Set(cells.values.compactMap(\.stringValue)) == ["4", "3"])
        // A switch that keeps Mail current fires nothing.
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        #expect(events.count == 1)
        // Breaking it fires null.
        _ = core.execute("focus_space", args: [.string("6")])
        try #require(events.count == 2)
        guard case .object(let none) = events[1] else { return }
        #expect(none["name"] == .null)
        #expect(none["cells"] == .object([:]))
    }

    @Test("the pure step: anchor, skip, wrap and a full circle")
    func pureStep() {
        let names = ["A", "B", "C"]
        let all: (String) -> Bool = { _ in true }
        func step(
            _ anchor: String?,
            _ by: Int,
            _ wrap: Bool,
            landing: Bool = false,
            _ eligible: (String) -> Bool
        ) -> String? {
            KiwiCore.lineupStep(
                names,
                from: anchor,
                by: by,
                wrap: wrap,
                landsOnAnchor: landing,
                eligible: eligible
            )
        }
        #expect(step("A", 1, false, all) == "B")
        #expect(step("C", 1, false, all) == nil)
        #expect(step("C", 1, true, all) == "A")
        #expect(step(nil, 1, false, all) == "A")
        #expect(step(nil, -1, false, all) == "C")
        #expect(step("A", 1, true, { $0 == "C" }) == "C")
        #expect(step("A", 1, true, { $0 == "A" }) == nil)
        // An anchor left rather than shown may show again.
        #expect(step("A", 1, true, landing: true, { $0 == "A" }) == "A")
    }

    @Test("the lineup family steps the lineups as space does Spaces")
    func gestureFamily() {
        #expect(
            GestureFamily.lineup.lua(.left)
                == "KiwiDesk.focus_lineup_next()"
        )
        #expect(
            GestureFamily.lineup.lua(.right)
                == "KiwiDesk.focus_lineup_previous()"
        )
        #expect(GestureFamily.lineup.stepsForward(.left) == true)
        #expect(GestureFamily.lineup.stepsForward(.right) == false)
        #expect(GestureFamily.lineup.stepsForward(.forward) == true)
    }
}

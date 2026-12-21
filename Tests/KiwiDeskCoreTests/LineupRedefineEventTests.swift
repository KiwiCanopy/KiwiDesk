import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A lineup defined again under its name while it stays the one
/// shown sends `lineup_change` with the new cells; the same cells
/// again send none (#4117).
@Suite("Lineup redefined in place (#4117)", .serialized)
@MainActor
struct LineupRedefineEventTests {
    /// One screen split side by side: Spaces 1 and 4 left, 2, 3 and
    /// 6 right; 1 and 2 shown. Each lineup is (name, left, right).
    private func makeCore(
        _ lineups: [(String, String, String)]
    ) -> (KiwiCore, Bool) {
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
        guard areas.count == 2 else { return (core, false) }
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0), (6, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(2), on: areas[1])
        let slots = areas.compactMap { id in
            core.state.workspaces[placement: id].flatMap {
                core.liveScreenOrder.slot(of: $0.key)?.description
            }
        }
        guard slots.count == 2 else { return (core, false) }
        for (name, left, right) in lineups {
            _ = core.execute(
                "define_lineup",
                args: [
                    .string(name),
                    .object([
                        slots[0]: .string(left), slots[1]: .string(right),
                    ]),
                ]
            )
        }
        return (core, true)
    }

    /// The `lineup_change` payloads from now on.
    private func recording(_ core: KiwiCore) -> () -> [JSONValue] {
        var events: [JSONValue] = []
        core.bus.addSink { event, data in
            if event == .lineupChange { events.append(data) }
        }
        return { events }
    }

    private func define(
        _ core: KiwiCore,
        _ name: String,
        _ cells: [String: String]
    ) -> CommandResponse {
        core.execute(
            "define_lineup",
            args: [.string(name), .object(cells.mapValues(JSONValue.string))]
        )
    }

    @Test("new cells on the shown lineup send its change")
    func newCellsSend() throws {
        let (core, ready) = makeCore([("Mail", "1", "2")])
        try #require(ready)
        try #require(core.lineupHistory.current == "Mail")
        let slots = try #require(core.lineupReadings.first?.cellMap)
        let left = try #require(slots.first { $0.value == "1" }?.key)
        let right = try #require(slots.first { $0.value == "2" }?.key)
        let events = recording(core)
        // Space 4 lays out on the left, so the right cell is not
        // live, and the lineup stays the one shown.
        let cells = [left: "1", right: "4"]
        #expect(define(core, "Mail", cells).isSuccess)
        try #require(core.lineupHistory.current == "Mail")
        let sent = events()
        #expect(sent.count == 1)
        let expected = JSONValue.object(cells.mapValues(JSONValue.string))
        guard case .object(let last)? = sent.last else {
            Issue.record("no lineup_change payload")
            return
        }
        #expect(last["cells"] == expected)
    }

    @Test("the same cells again send none")
    func sameCellsSendNone() throws {
        let (core, ready) = makeCore([("Mail", "1", "2")])
        try #require(ready)
        try #require(core.lineupHistory.current == "Mail")
        let cells = try #require(core.lineupReadings.first?.cellMap)
        let events = recording(core)
        #expect(define(core, "Mail", cells).isSuccess)
        #expect(events().isEmpty)
    }
}

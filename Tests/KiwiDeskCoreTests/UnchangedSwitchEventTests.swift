import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A switch that changes neither the active Space nor any area's
/// shown Space emits no `space_change`, and still retiles, adds no
/// visit and settles the lineup (#3845).
@Suite("Unchanged switch events (#3845)")
@MainActor
struct UnchangedSwitchEventTests {
    /// One screen split side by side: Spaces 1 and 4 left, 2 and 3
    /// right; 1 shown left and focused, 2 shown right.
    private func makeCore() throws -> (KiwiCore, [PlacementID]) {
        let core = makeTestCore()
        let size = CGSize(width: 3440, height: 1440)
        let display = Display(
            id: DisplayID(7),
            name: "Wide",
            frame: CGRect(origin: .zero, size: size)
        )
        let split = try #require(
            ScreenSplit.whole(
                width: Int(size.width),
                height: Int(size.height)
            ).splitting(0, .sideBySide)
        )
        core.state.workspaces.setAreaSplits([display.fingerprint: split])
        core.state.workspaces.upsertDisplay(display)
        let areas = core.state.workspaces.placements(of: display.id)
            .map(\.id)
        try #require(areas.count == 2)
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(2), on: areas[1])
        return (core, areas)
    }

    /// The `space_change` and `lineup_change` events `body` fires.
    private func events(
        _ core: KiwiCore,
        during body: () -> Void
    ) -> [KiwiNotification] {
        var seen: [KiwiNotification] = []
        let token = core.bus.addSink { event, _ in
            if event == .spaceChange || event == .lineupChange {
                seen.append(event)
            }
        }
        body()
        core.bus.removeSink(token)
        return seen
    }

    private func run(_ core: KiwiCore, _ verb: String, _ args: String...) {
        let reply = core.execute(verb, args: args.map { .string($0) })
        #expect(reply.isSuccess, "\(verb) \(args)")
    }

    @Test("focus_space twice fires one event")
    func focusSpaceTwice() throws {
        let (core, _) = try makeCore()
        let seen = events(core) {
            run(core, "focus_space", "3")
            run(core, "focus_space", "3")
        }
        #expect(seen == [.spaceChange])
    }

    /// `ensureSpace` activates the first Space itself, so a reading
    /// taken after it would miss this arrival.
    @Test("the first Space of all fires its event")
    func firstSpace() throws {
        let core = makeTestCore()
        core.state.workspaces = WorkspaceManager()
        try #require(core.state.workspaces.activeSpace == nil)
        let seen = events(core) {
            run(core, "focus_space", "3")
            run(core, "focus_space", "3")
        }
        #expect(seen == [.spaceChange])
    }

    @Test("focus_spaces naming the shown Spaces fires none, retiles once")
    func focusSpacesShown() throws {
        let (core, areas) = try makeCore()
        run(core, "focus_spaces", "4", "3")
        let keys: [SpaceHistory.Key] = [
            .area(areas[0]), .area(areas[1]), .allScreens,
        ]
        let lengths = {
            keys.map {
                core.spaceHistory.trails.entries(under: $0).list.count
            }
        }
        let before = lengths()
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let seen = events(core) { run(core, "focus_spaces", "4", "3") }
        #expect(seen.isEmpty)
        #expect(meter.snapshot(reset: false).counts.retiles == 1)
        #expect(lengths() == before)
    }

    /// Each half of the comparison alone: the focus moves between
    /// two shown Spaces, then an area changes under a still focus.
    @Test("a moved focus and a changed area each fire one event")
    func eachHalfFires() throws {
        let (core, _) = try makeCore()
        #expect(
            events(core) { run(core, "focus_space", "2") }
                == [.spaceChange]
        )
        #expect(
            events(core) { run(core, "focus_spaces", "4") }
                == [.spaceChange]
        )
        #expect(core.state.workspaces.activeSpace == SpaceID(2))
    }

    /// A config apply, a restore or a wake announces more than the
    /// shown Spaces, so the gate is the switch's alone.
    @Test("the emitter fires with nothing changed")
    func emitterIsUngated() throws {
        let (core, _) = try makeCore()
        let seen = events(core) {
            core.emitSpaceChange()
            core.emitSpaceChange()
        }
        #expect(seen == [.spaceChange, .spaceChange])
    }

    @Test("a lineup of the shown Spaces fires lineup_change alone")
    func lineupOverTheSameSpaces() throws {
        let (core, areas) = try makeCore()
        let slots = areas.compactMap { id in
            core.state.workspaces[placement: id].flatMap {
                core.liveScreenOrder.slot(of: $0.key)?.description
            }
        }
        try #require(slots.count == 2)
        for (name, cells) in [
            ("Both", [slots[0]: "1", slots[1]: "2"]),
            ("Left", [slots[0]: "1"]),
        ] {
            let reply = core.execute(
                "define_lineup",
                args: [
                    .string(name),
                    .object(cells.mapValues { .string($0) }),
                ]
            )
            #expect(reply.isSuccess, "\(name)")
        }
        run(core, "focus_lineup", "Both")
        #expect(core.lineupHistory.current == "Both")
        let repick = events(core) { run(core, "focus_lineup", "Left") }
        #expect(repick == [.lineupChange])
        #expect(core.lineupHistory.current == "Left")
        #expect(events(core) { run(core, "focus_lineup", "Left") } == [])
    }
}

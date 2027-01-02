import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Space switch re-sends the windows of the Space that came into
/// view, and leaves the ones of a Space that stayed shown in another
/// area where they are, unless an app moved one of them.
@Suite("Space switch beside a Space that stays", .serialized)
@MainActor
struct SpaceSwitchStayingTests {
    let staying = [WindowID(21), WindowID(22)]
    let arriving = [WindowID(41), WindowID(42)]

    /// One screen split side by side: Spaces 1 and 4 left, 2 right;
    /// 1 active and 2 shown, every window at its placed frame.
    func makeCore() throws -> (KiwiCore, WorkMeter) {
        let core = makeTestCore()
        core.tiler.animation.isEnabled = false
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 3440, height: 1440)
        }
        let size = CGSize(width: 3440, height: 1440)
        let display = Display(
            id: DisplayID(7),
            name: "Wide",
            frame: CGRect(origin: .zero, size: size)
        )
        let split = try #require(
            ScreenSplit.whole(width: 3440, height: 1440)
                .splitting(0, .sideBySide)
        )
        core.state.workspaces.setAreaSplits([display.fingerprint: split])
        core.state.workspaces.upsertDisplay(display)
        let areas = core.state.workspaces.placements(of: display.id)
            .map(\.id)
        try #require(areas.count == 2)
        for (space, area) in [(1, 0), (2, 1), (4, 0)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        for (ids, space) in [
            ([WindowID(11)], 1), (staying, 2), (arriving, 4),
        ] {
            for id in ids {
                core.state.apply(
                    .windowCreated(
                        ManagedWindow(id: id, pid: 1, appName: "A")
                    )
                )
                core.state.workspaces.add(id, to: SpaceID(space))
            }
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(2), on: areas[1])
        // Pays what the setup's own arrivals owe.
        for _ in 0..<2 { try settle(core) }
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        return (core, meter)
    }

    /// Every window answers where it was last placed.
    func echo(_ core: KiwiCore) throws {
        for id in [WindowID(11)] + staying + arriving {
            let frame = try #require(core.tiler.placements.recent(id))
            core.handle(.windowResized(id, frame))
        }
    }

    /// A switch's settle, each window answering it.
    func settle(_ core: KiwiCore) throws {
        core.settleSpaceSwitch()
        try echo(core)
    }

    func issued(_ meter: WorkMeter) -> Int {
        meter.snapshot(reset: true).counts.framesIssued
    }

    @Test("the switch and its settle spare the Space that stays")
    func staysAreSpared() throws {
        let (core, meter) = try makeCore()
        core.execute("focus_space", args: [.string("4")])
        #expect(issued(meter) == arriving.count)
        try echo(core)
        _ = issued(meter)
        try settle(core)
        #expect(issued(meter) == arriving.count)
        // The settle paid it.
        core.retile(animated: false, pass: .spaceSwitch)
        #expect(issued(meter) == 0)
    }

    /// A window moved into a Space that stays shown: its Space arrived
    /// nowhere, so only the state frame says the app dropped the ask.
    @Test("an ask the app never answered is sent again")
    func droppedAskIsSentAgain() throws {
        let (core, meter) = try makeCore()
        let joined = staying[0]
        let slot = try #require(core.tiler.placements.recent(joined))
        core.state.apply(
            .windowResized(joined, slot.offsetBy(dx: -900, dy: 0))
        )
        core.tiler.setFrame(joined, slot)
        _ = issued(meter)
        core.retile(animated: false, pass: .spaceSwitch)
        #expect(issued(meter) == 1)
        // An event pass waits for the answer.
        core.retile()
        #expect(issued(meter) == 0)
    }

    @Test("a window an app moved by itself is put back")
    func movedWindowIsPutBack() throws {
        let (core, meter) = try makeCore()
        let moved = staying[0]
        let slot = try #require(core.tiler.placements.recent(moved))
        // Straight into state: no correction of its own runs first.
        core.state.apply(
            .windowResized(moved, slot.offsetBy(dx: -200, dy: 90))
        )
        // What the ledger holds after the switch is the switch's own.
        core.tiler.placements.forget(moved)
        core.execute("focus_space", args: [.string("4")])
        #expect(issued(meter) == arriving.count + 1)
        #expect(core.tiler.placements.recent(moved) == slot)
    }

    @Test("a frame still on its way elsewhere hides no window")
    func askSentElsewhereIsReissued() throws {
        let (core, meter) = try makeCore()
        let stray = staying[0]
        let slot = try #require(core.tiler.placements.recent(stray))
        // Sent away, and the app has not answered: state still reads
        // the slot.
        core.tiler.setFrame(stray, slot.offsetBy(dx: -300, dy: 0))
        try #require(core.state.windows[stray]?.frame == slot)
        _ = issued(meter)
        core.execute("focus_space", args: [.string("4")])
        #expect(issued(meter) == arriving.count + 1)
    }

    @Test("a Desktop switch's pass still re-sends every window")
    func fullReissueSparesNothing() throws {
        let (core, meter) = try makeCore()
        core.retile(animated: false, pass: .reissue)
        #expect(issued(meter) == staying.count + 1)
    }

    @Test("a Space that changed its place arrives there")
    func movedSpaceArrives() {
        let left = PlacementID(display: DisplayID(1), area: 0)
        let right = PlacementID(display: DisplayID(1), area: 1)
        let one = SpaceID(1)
        var ledger = SpaceArrivals()
        func pass(_ place: PlacementID?) -> Set<SpaceID> {
            ledger.pass(shown: [one: place], reissuing: true)
        }
        #expect(pass(left).isEmpty)
        #expect(pass(left).isEmpty)
        ledger.settles()
        #expect(pass(left).isEmpty)
        #expect(pass(left) == [one])
        #expect(pass(right).isEmpty)
        // An event pass pays nothing, and the settle waits for its own.
        ledger.settles()
        #expect(ledger.pass(shown: [one: right], reissuing: false).isEmpty)
        #expect(pass(right).isEmpty)
        #expect(pass(right) == [one])
        // A Space arriving on a settle's pass has its own ahead.
        ledger.settles()
        #expect(pass(nil).isEmpty)
        #expect(pass(nil).isEmpty)
    }
}

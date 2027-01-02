import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What a switch's settle pays, and what keeps an arrival owed until
/// one has run. Beside the suite whose fixture it shares, split for the
/// file ceiling.
extension SpaceSwitchStayingTests {
    @Test("the scheduled settle pays the arrival")
    func scheduledSettlePays() async throws {
        let (core, _) = try makeCore()
        core.execute("focus_space", args: [.string("4")])
        #expect(core.tiler.spaceArrivals.owed == [SpaceID(4)])
        await core.deferred.task(for: .spaceSettle)?.value
        #expect(core.tiler.spaceArrivals.owed.isEmpty)
    }

    /// Quick presses run passes of their own before the settle, and an
    /// app may have dropped every frame they sent.
    @Test("presses before the settle do not spend what it sends again")
    func quickPressesKeepTheSettle() throws {
        let (core, meter) = try makeCore()
        core.execute("focus_space", args: [.string("4")])
        for _ in 0..<3 {
            core.execute("focus_space", args: [.string("4")])
            core.retile(animated: false, pass: .spaceSwitch)
        }
        // State reads the slots, as an echo from an earlier visit
        // leaves it.
        try echo(core)
        _ = issued(meter)
        try settle(core)
        #expect(issued(meter) == arriving.count)
    }

    /// The first press's settle waits for the hand, the second press
    /// takes it in, and the app dropped the first move.
    @Test(
        "a held settle the next press takes in is not the last word",
        arguments: [false, true]
    )
    func heldSettleStaysOwed(staleEcho: Bool) throws {
        let (core, meter) = try makeCore()
        core.execute("focus_space", args: [.string("4")])
        #expect(issued(meter) == arriving.count)
        core.tiler.motionGate.quiescence.sinceMouseMoved = { 0 }
        core.settleSpaceSwitch()
        try #require(core.tiler.motionGate.owed != nil)
        #expect(issued(meter) == 0)
        // The next press sends the dropped frames again.
        core.execute("focus_space", args: [.string("2")])
        #expect(core.tiler.motionGate.owed == nil)
        #expect(issued(meter) == arriving.count)
        // So does its own settle, where state reads the slots from an
        // earlier visit's echo too.
        if staleEcho { try echo(core) }
        core.tiler.motionGate.quiescence.sinceMouseMoved = { 10 }
        _ = issued(meter)
        core.settleSpaceSwitch()
        #expect(issued(meter) == arriving.count)
        #expect(core.tiler.spaceArrivals.owed.isEmpty)
    }

    /// The hand rests before any other press: the held settle runs.
    @Test("a settle the gate held pays once it runs")
    func heldSettlePays() throws {
        let (core, meter) = try makeCore()
        core.execute("focus_space", args: [.string("4")])
        try echo(core)
        core.tiler.motionGate.quiescence.sinceMouseMoved = { 0 }
        _ = issued(meter)
        core.settleSpaceSwitch()
        #expect(issued(meter) == 0)
        #expect(core.tiler.spaceArrivals.owed == [SpaceID(4)])
        core.tiler.motionGate.quiescence.sinceMouseMoved = { 10 }
        core.retile(animated: false)
        #expect(issued(meter) == arriving.count)
        #expect(core.tiler.spaceArrivals.owed.isEmpty)
    }

    /// A Desktop switch right behind it stands the settle down.
    @Test("a settle that stood down leaves the Space owed")
    func cancelledSettlePaysNothing() async throws {
        let (core, meter) = try makeCore()
        core.execute("focus_space", args: [.string("4")])
        // Never old enough, however long the runner takes to wake.
        core.lastDesktopSwitch = .distantFuture
        try echo(core)
        _ = issued(meter)
        await core.deferred.task(for: .spaceSettle)?.value
        #expect(issued(meter) == 0)
        #expect(core.tiler.spaceArrivals.owed == [SpaceID(4)])
        core.retile(animated: false, pass: .spaceSwitch)
        #expect(issued(meter) == arriving.count)
    }

    /// It follows the focus: onto a Space that arrives while its own
    /// stays shown, or between two that both stay.
    @Test(
        "a settle sends a window that is sticky everywhere again",
        arguments: [(21, 4), (11, 2), (41, 2)]
    )
    func settleResendsTheVisitor(raw: Int, space: Int) throws {
        let (core, _) = try makeCore()
        let visitor = WindowID(UInt32(raw))
        var window = try #require(core.state.windows[visitor])
        window.stickyScope = .global
        core.state.windows.upsert(window)
        for _ in 0..<2 { try settle(core) }
        core.execute("focus_space", args: [.string("\(space)")])
        try echo(core)
        // The app dropped the switch's ask, and state still reads it.
        core.tiler.placements.forget(visitor)
        core.settleSpaceSwitch()
        #expect(core.tiler.placements.recent(visitor) != nil)
    }

    /// Shown before and after, in another area: its windows are as much
    /// in transition as an arriving Space's.
    @Test("a shown Space that changes its area arrives there")
    func movedShownSpaceArrives() throws {
        let (core, meter) = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.assign(SpaceID(1), to: areas[1])
        core.state.workspaces.show(SpaceID(1), on: areas[1])
        core.retile(animated: false, pass: .spaceSwitch)
        #expect(core.tiler.spaceArrivals.owed.contains(SpaceID(1)))
        try echo(core)
        _ = issued(meter)
        core.retile(animated: false, pass: .spaceSwitch)
        #expect(issued(meter) > 0)
    }

    /// A screen change can move a window of a Space that stays shown
    /// without a report.
    @Test("a follow after an unplug spares no Space, nor does its settle")
    func unplugFollowSparesNothing() async throws {
        let (core, meter) = try makeCore()
        let followed = core.payUnplugFocus(
            UnplugFocus(
                window: arriving[0],
                screen: "gone",
                at: .now,
                wallAt: Date()
            )
        )
        #expect(followed)
        #expect(issued(meter) == arriving.count + staying.count)
        try echo(core)
        _ = issued(meter)
        await core.deferred.task(for: .spaceSettle)?.value
        #expect(issued(meter) == arriving.count + staying.count)
    }
}

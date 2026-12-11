import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Where the focus ends after a switch onto a Space with nothing to
/// focus, once the other area's floats are up (#463, #3826).
extension ShownAreaRaiseSequenceTests {
    /// Apps no test process is.
    private static let otherApp: pid_t = 900_111
    private static let floatApp: pid_t = 900_222

    /// Gives the other area's float an app of its own, which a raise
    /// brings in front of `front`.
    private func raisesSteal(
        from front: pid_t,
        to thief: pid_t = floatApp,
        in core: KiwiCore,
        _ server: FakeWindowServer
    ) {
        core.state.windows.remove(Self.laneFloat)
        core.eventLoop.elements[Self.pid]?[Self.laneFloat] = nil
        add(30, pid: Self.floatApp, floating: true, to: 3, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.frontmostPIDProvider = {
            server.raised.isEmpty ? front : thief
        }
    }

    /// The key window stays on screen in the other area, so it gets
    /// the key back from the float raised beside it.
    @Test(
        "A key window still shown takes the focus back from a raise",
        arguments: [([3, 33, 30, 1], true), ([3, 30, 33, 1], false)]
            as [([UInt32], Bool)]
    )
    func shownKeyWindowIsRestored(
        order: [UInt32],
        raises: Bool
    ) async throws {
        let (core, server) = try makeCore(stacking: order, active: 3)
        add(33, to: 3, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        #expect(server.raised == (raises ? [Self.laneFloat] : []))
        #expect((core.zOrderRaiseEchoes[Self.laneTile] != nil) == raises)
    }

    /// The front app is none of KiwiDesk's, so the last focus, another
    /// app's, is no echo to expect.
    @Test("An unmanaged front app takes the focus back from a raise")
    func unmanagedAppIsRestored() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        raisesSteal(from: Self.otherApp, in: core, server)
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        var yields = 0
        core.desktopYield.focus = {
            yields += 1
            return nil
        }
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        #expect(activated == [Self.otherApp])
        #expect(yields == 0)
        #expect(core.zOrderRaiseEchoes[Self.tile] == nil)
    }

    /// A float drawn on the empty Space holds off the yield, so the
    /// app keeps the front; its report would switch the Space back.
    @Test("The stashed window's app is restored, its report an echo")
    func stashedAppIsRestoredAsAnEcho() async throws {
        let (core, server) = try makeCore(stacking: [50, 3, 30, 1])
        raisesSteal(from: Self.pid, in: core, server)
        add(50, floating: true, sticky: .global, to: 3, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(activated == [Self.pid])
        #expect(core.zOrderRaiseEchoes[Self.tile] != nil)
    }

    /// Each would switch the Desktop: the window's own refusal, and an
    /// app with its windows on another Desktop (#1345).
    @Test(
        "A hand-back that would switch the Desktop is dropped",
        arguments: [true, false]
    )
    func crossingHandBackIsDropped(window: Bool) async throws {
        let (core, server) = try makeCore(
            stacking: [3, 33, 30, 1],
            active: window ? 3 : 1
        )
        if window {
            add(33, to: 3, in: core)
            core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
            core.windowIsOnScreen = { $0 == Self.laneTile ? false : nil }
        } else {
            raisesSteal(from: Self.otherApp, in: core, server)
            core.openOrFocus.activationStaysHere = { _ in false }
        }
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        try #require(server.raised == [Self.laneFloat])
        #expect(activated.isEmpty)
        #expect(core.zOrderRaiseEchoes[Self.laneTile] == nil)
    }

    /// An older raise still draining would lift floats this switch
    /// stashed, behind the yield.
    @Test("A switch with nothing to raise supersedes a running raise")
    func emptyPassesSupersede() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.state.workspaces.remove(Self.laneFloat)
        let running = core.zOrderRaiseGeneration.value
        core.execute("focus_space", args: [.string("2")])
        #expect(core.zOrderRaiseGeneration.value != running)
    }

    @Test("A user who moved on during the raises keeps the focus")
    func movedOnStandsDown() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        raisesSteal(from: Self.pid, to: Self.otherApp, in: core, server)
        var yields = 0
        core.desktopYield.focus = {
            yields += 1
            return nil
        }
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        try #require(server.raised == [Self.laneFloat])
        #expect(yields == 0)
    }

    /// The earlier raise lends its float's app the front; the key
    /// still belongs to the window this switch stashed.
    @Test("A switch during another raise still yields")
    func runningRaiseIsNoFocus() async throws {
        let (core, server) = try makeCore(stacking: [30, 3, 1])
        raisesSteal(from: Self.floatApp, in: core, server)
        core.zOrderRaiseEchoes[Self.laneFloat] = core.wallClock()
        core.zOrderRestoresInFlight = 1
        var yields = 0
        core.desktopYield.focus = {
            yields += 1
            return nil
        }
        core.execute("focus_space", args: [.string("2")])
        core.zOrderRestoresInFlight -= 1
        try await settle(core)
        #expect(yields == 1)
    }

    /// Drawn in the other area, it is no recipient here.
    @Test("A sticky float in another area holds off no yield")
    func stickyElsewhereStillYields() async throws {
        let (core, server) = try makeCore(stacking: [50, 3, 1])
        core.state.workspaces.remove(Self.laneFloat)
        core.state.windows.remove(Self.laneFloat)
        add(50, floating: true, sticky: .display, to: 3, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        var yields = 0
        core.desktopYield.focus = {
            yields += 1
            return nil
        }
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        #expect(server.raised.isEmpty)
        #expect(yields == 1)
    }

    /// Its home is the other area's Space, but it is drawn here.
    @Test("A sticky float drawn on the empty Space keeps its focus")
    func stickyHereIsNoEcho() async throws {
        let (core, _) = try makeCore(stacking: [50, 3, 1])
        add(50, floating: true, sticky: .global, to: 3, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.activate(SpaceID(2))
        core.zOrderRaiseEchoes[WindowID(50)] = core.wallClock()
        core.handle(.windowFocused(WindowID(50)))
        #expect(core.state.workspaces.lastFocused == WindowID(50))
    }
}

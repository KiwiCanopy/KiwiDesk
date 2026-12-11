import ApplicationServices
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which app keeps the front when a raise sequence ends (#3847): the
/// anchor's, unless the user moved on while it ran.
@Suite("Raise hand-back (#3847)", .serialized)
@MainActor
struct RaiseHandBackTests {
    typealias Desk = ShownAreaRaiseSequenceTests

    /// Pids no process holds, so a raise of one reaches no app.
    nonisolated static let anchorApp: pid_t = 4_000_001
    nonisolated static let laneApp: pid_t = 4_000_002
    nonisolated static let floatApp: pid_t = 4_000_003
    nonisolated static let otherApp: pid_t = 4_000_004

    @MainActor
    final class Rig {
        let core: KiwiCore
        let server: FakeWindowServer
        var front: pid_t? = RaiseHandBackTests.anchorApp

        init(
            _ made: (KiwiCore, FakeWindowServer),
            laneApp: pid_t = RaiseHandBackTests.laneApp
        ) {
            (core, server) = made
            own(Desk.tile, by: RaiseHandBackTests.anchorApp)
            own(Desk.laneTile, by: laneApp)
            own(Desk.laneFloat, by: RaiseHandBackTests.floatApp)
            core.frontmostPIDProvider = { [unowned self] in front }
        }

        func own(_ id: WindowID, by pid: pid_t) {
            guard let old = core.state.windows[id] else { return }
            var window = ManagedWindow(
                id: id,
                pid: pid,
                appName: "App\(pid)",
                frame: old.frame,
                stickyScope: old.stickyScope
            )
            window.isFloating = old.isFloating
            core.state.windows.upsert(window)
            core.eventLoop.elements[old.pid]?[id] = nil
            core.eventLoop.elements[pid, default: [:]][id] =
                AXUIElementCreateApplication(pid)
        }

        /// The windows KiwiDesk focused, read off its own stamps.
        var handedBack: Set<WindowID> { Set(core.selfRaiseStamps.keys) }

        func finish() async throws {
            try await Desk().settle(core)
            core.deferred.cancel(.focusFollow)
        }
    }

    enum Closer: CaseIterable { case floats, tiles }

    /// Starts one sequence of either kind with the anchor focused.
    private func start(
        _ closer: Closer,
        laneApp: pid_t = Self.laneApp
    ) throws -> Rig {
        let desk = Desk()
        let made = try desk.makeCore(stacking: [3, 30, 1, 11])
        if closer == .tiles {
            desk.add(11, to: 1, in: made.0)
            made.0.state.workspaces.focus(Desk.tile, in: SpaceID(1))
        }
        let rig = Rig(made, laneApp: laneApp)
        begin(closer, rig)
        return rig
    }

    private func begin(_ closer: Closer, _ rig: Rig) {
        switch closer {
        case .floats:
            rig.core.raiseFloatsAndSticky(thenFocus: Desk.tile)
        case .tiles:
            rig.own(WindowID(11), by: Self.floatApp)
            rig.core.raiseSequentially(
                [WindowID(11)],
                thenFocus: Desk.tile,
                above: [Desk.tile]
            )
        }
    }

    @Test(
        "With no switch the anchor takes the focus back",
        arguments: Closer.allCases,
        [anchorApp, floatApp, nil] as [pid_t?]
    )
    func reassertsTheAnchor(closer: Closer, front: pid_t?) async throws {
        let rig = try start(closer)
        rig.front = front
        try await rig.finish()
        try #require(!rig.server.raised.isEmpty)
        #expect(rig.handedBack == [Desk.tile])
    }

    /// macOS has not reported the window yet, so the app in front is
    /// the only sign of the switch.
    @Test(
        "An app that came forward during the raise keeps the front",
        arguments: Closer.allCases
    )
    func unreportedSwitchStands(closer: Closer) async throws {
        let rig = try start(closer)
        rig.front = Self.otherApp
        rig.core.floatRaiseDebt.owed = Desk.tile
        try await rig.finish()
        try #require(!rig.server.raised.isEmpty)
        #expect(rig.handedBack.isEmpty)
        #expect(rig.core.floatRaiseDebt.owed == nil)
        #expect(rig.core.floatRaiseDebt.restoresInFlight == 0)
    }

    /// The raised float's app holds the front, and only the report
    /// says which of its windows the user took.
    @Test(
        "A reported window of the float's own app takes the front back",
        arguments: Closer.allCases
    )
    func sameAppYields(closer: Closer) async throws {
        let rig = try start(closer, laneApp: Self.floatApp)
        rig.front = Self.floatApp
        rig.core.handle(.windowFocused(Desk.laneTile))
        rig.core.deferred.cancel(.focusFollow)
        try await Desk().settle(rig.core)
        #expect(rig.handedBack == [Desk.laneTile])
        #expect(rig.core.deferred.task(for: .focusFollow) != nil)
        rig.core.deferred.cancel(.focusFollow)
    }

    @Test("A lent front goes back to the window the user took")
    func lentFrontYields() async throws {
        let rig = try start(.floats)
        rig.core.handle(.windowFocused(Desk.laneTile))
        rig.front = Self.floatApp
        try await rig.finish()
        #expect(rig.handedBack == [Desk.laneTile])
    }

    @Test("A newer key on a Desktop nobody shows is not raised")
    func crossingKeyStandsDown() async throws {
        let rig = try start(.floats)
        rig.core.handle(.windowFocused(Desk.laneTile))
        rig.front = Self.laneApp
        rig.core.windowIsOnScreen = { $0 == Desk.laneTile ? false : nil }
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    /// An activation of ours still on its way shows the app left.
    @Test("An app in front since before the raise is no switch")
    func frontSinceTheStartIsNoSwitch() async throws {
        let rig = try start(.floats)
        try await rig.finish()
        rig.core.selfRaiseStamps = [:]
        rig.server.land(Desk.laneTile, after: 0)
        rig.front = Self.otherApp
        rig.core.raiseFloatsAndSticky(thenFocus: Desk.tile)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("A window KiwiDesk left a moment ago takes no focus back")
    func lateOwnRaiseIsNoSwitch() async throws {
        let rig = try start(.floats)
        rig.core.stampSelfRaise(Desk.laneTile, now: rig.core.wallClock())
        rig.front = Self.laneApp
        try await rig.finish()
        #expect(rig.handedBack.contains(Desk.tile))
    }

    @Test(
        "An app KiwiDesk brings forward keeps the front it was asked for",
        arguments: [false, true]
    )
    func ownActivation(superseded: Bool) async throws {
        let desk = Desk()
        let rig = Rig(try desk.makeCore(stacking: [3, 30, 1]))
        rig.core.openOrFocus.activate = { _ in }
        if superseded {
            rig.core.state.workspaces.activate(SpaceID(2))
            rig.core.activateApp(Self.otherApp)
            rig.core.state.workspaces.activate(SpaceID(1))
        }
        rig.core.raiseFloatsAndSticky(thenFocus: Desk.tile)
        if !superseded { rig.core.activateApp(Self.otherApp) }
        rig.front = Self.otherApp
        try await rig.finish()
        #expect(rig.handedBack == (superseded ? [Desk.tile] : []))
    }

    /// The second sequence starts with the user's app already in
    /// front; the running one knows which app was there before.
    @Test("A sequence inside a running one keeps its front")
    func overlapKeepsTheFirstFront() async throws {
        let rig = try start(.floats)
        rig.front = Self.otherApp
        begin(.floats, rig)
        #expect(rig.core.raiseHandBack.baseline?.front == Self.anchorApp)
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    /// The second sequence finds the float in place and releases its
    /// stamp; the first one raised it and handed nothing back.
    @Test("A superseded sequence's raise is still no switch")
    func overlapKeepsTheLentApp() async throws {
        let rig = try start(.floats)
        // Blocks the main actor, so the first completion waits.
        for _ in 0..<1000 where rig.server.raised.isEmpty { usleep(1000) }
        try #require(rig.server.raised == [Desk.laneFloat])
        rig.front = Self.floatApp
        begin(.floats, rig)
        try await rig.finish()
        try #require(rig.server.raised == [Desk.laneFloat])
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("A float left in place lends its app nothing")
    func unraisedFloatLendsNothing() async throws {
        let rig = Rig(try Desk().makeCore(stacking: [30, 3, 1]))
        begin(.floats, rig)
        try #require(rig.core.zOrderRestoresInFlight == 1)
        rig.front = Self.floatApp
        try await rig.finish()
        try #require(rig.server.raised.isEmpty)
        #expect(rig.handedBack.isEmpty)
    }

    /// The visitor is the live anchor, so it is no newer key, and the
    /// active Space's own focus still names the tile.
    @Test("A sticky visitor taken during a restore keeps the focus")
    func visitorYields() async throws {
        let desk = Desk()
        let rig = try start(.tiles)
        desk.add(12, floating: true, sticky: .global, to: 3, in: rig.core)
        rig.own(WindowID(12), by: Self.floatApp)
        rig.front = Self.floatApp
        rig.core.handle(.windowFocused(WindowID(12)))
        try #require(rig.core.focusedWindowID == WindowID(12))
        try #require(rig.core.activeSpace?.focused == Desk.tile)
        try await rig.finish()
        #expect(!rig.handedBack.contains(Desk.tile))
        #expect(rig.handedBack.contains(WindowID(12)))
    }

    @Test("A sequence for another anchor reads the front anew")
    func newAnchorReadsTheFront() async throws {
        let rig = try start(.floats)
        rig.front = Self.otherApp
        Desk().add(10, floating: true, to: 1, in: rig.core)
        rig.core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        rig.core.raiseFloatsAndSticky(thenFocus: WindowID(10))
        #expect(rig.core.raiseHandBack.baseline?.front == Self.otherApp)
        try await rig.finish()
    }

    /// A switch's settle reads the app it left still in front, which
    /// is also what ⌘Tab back to that app looks like (#463).
    @Test("A switch's settle leaves a newer key alone")
    func switchSettleStandsDown() async throws {
        let rig = try start(.floats)
        try await rig.finish()
        rig.core.selfRaiseStamps = [:]
        rig.front = Self.laneApp
        rig.core.reassertSwitchFocus(
            priorFrontmost: Self.laneApp,
            context: "test"
        )
        try #require(rig.handedBack == [Desk.tile])
        rig.core.selfRaiseStamps = [:]
        rig.core.handle(.windowFocused(Desk.laneTile))
        rig.core.reassertSwitchFocus(
            priorFrontmost: Self.laneApp,
            context: "test"
        )
        #expect(rig.handedBack.isEmpty)
        rig.core.deferred.cancel(.floatRaise)
        rig.core.deferred.cancel(.focusFollow)
    }
}

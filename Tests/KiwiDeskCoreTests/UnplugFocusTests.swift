import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// On unplug, focus follows the window (#3644 ▸ ruling 4 of the
/// 6.0.0 roadmap questions): where the focused window's screen
/// vanished, its Space becomes the active one on the screen it
/// landed on. Replays the held-Space desk: window 10 in the DELL's
/// Space 3, window 13 in the built-in's Space 1.
@Suite("Unplug focus follows the window (#3644)", .serialized)
@MainActor
struct UnplugFocusTests {
    private let desk = HeldSpaceDesk()

    private func focused(on id: Int) throws -> (KiwiCore, Log) {
        let core = try desk.docked()
        let log = Log()
        core.onLog = { log.lines.append($0) }
        let window = WindowID(UInt32(id))
        let space = try #require(core.state.workspaces.space(of: window))
        core.state.workspaces.activate(space)
        core.focusWindow(window, refocusRetile: false, warp: false)
        #expect(core.focusedWindowID == window)
        return (core, log)
    }

    @Test("the focused window's Space becomes active where it landed")
    func followsTheWindow() throws {
        let (core, log) = try focused(on: 10)
        core.handle(.displaysChanged([desk.builtIn]))
        let space = try #require(
            core.state.workspaces.space(of: WindowID(10))
        )
        #expect(core.state.workspaces.display(of: space) == desk.builtIn.id)
        #expect(core.state.workspaces.activeSpace == space)
        #expect(core.focusedWindowID == WindowID(10))
        #expect(log.lines.contains { $0.contains("unplug focus: Space") })
        #expect(core.state.settling == SettlingReading())
    }

    /// The user moved to another Space of the surviving screen
    /// before the settle: the survivor owes no switch back.
    @Test("a focus on a screen still connected moves nothing")
    func survivorStaysWhereTheUserWent() async throws {
        let (core, log) = try focused(on: 13)
        core.timings.monitorSettleDelay = .milliseconds(100)
        core.handle(.displaysChanged([desk.builtIn]))
        core.state.workspaces.activate(SpaceID(2))
        await core.deferred.task(for: .monitorSettle)?.value
        #expect(core.state.workspaces.activeSpace == SpaceID(2))
        #expect(!log.lines.contains { $0.contains("unplug focus") })
    }

    @Test("a full-screen focus owes no follow")
    func fullScreenOwesNothing() throws {
        let (core, log) = try focused(on: 10)
        var window = try #require(core.state.windows[WindowID(10)])
        window.isFullscreen = true
        core.state.windows.upsert(window)
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(!log.lines.contains { $0.contains("unplug focus: Space") })
    }

    @Test("a focus on a screen still connected owes nothing")
    func survivorMovesNothing() throws {
        let (core, log) = try focused(on: 13)
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(!log.lines.contains { $0.contains("unplug focus") })
    }

    /// The wall clock steps between the report and the press, since
    /// `makeTestCore` freezes it and a tie reads as "since".
    @Test("a press since the report stands the follow down")
    func pressStandsDown() async throws {
        let (core, log) = try focused(on: 10)
        let base = core.wallClock()
        core.timings.monitorSettleDelay = .milliseconds(100)
        core.handle(.displaysChanged([desk.builtIn]))
        core.wallClock = { base.addingTimeInterval(1) }
        core.stampLeftClick(at: CGPoint(x: 10, y: 10))
        await core.deferred.task(for: .monitorSettle)?.value
        #expect(log.lines.contains { $0.contains("not followed") })
        #expect(!log.lines.contains { $0.contains("unplug focus: Space") })
    }

    @Test("a press before the report still follows")
    func pressBeforeFollows() async throws {
        let (core, log) = try focused(on: 10)
        let base = core.wallClock()
        core.stampLeftClick(at: CGPoint(x: 10, y: 10))
        core.wallClock = { base.addingTimeInterval(1) }
        core.timings.monitorSettleDelay = .milliseconds(100)
        core.handle(.displaysChanged([desk.builtIn]))
        await core.deferred.task(for: .monitorSettle)?.value
        #expect(log.lines.contains { $0.contains("unplug focus: Space") })
    }

    @Test("a commanded focus since the report stands the follow down")
    func commandedFocusStandsDown() async throws {
        let (core, log) = try focused(on: 10)
        core.timings.monitorSettleDelay = .milliseconds(100)
        core.handle(.displaysChanged([desk.builtIn]))
        core.focusWindow(WindowID(13), refocusRetile: false, warp: false)
        await core.deferred.task(for: .monitorSettle)?.value
        #expect(log.lines.contains { $0.contains("not followed") })
        #expect(!log.lines.contains { $0.contains("unplug focus: Space") })
    }

    @Test("a load inside the wait drops the owed focus")
    func supersedeDropsTheDebt() throws {
        let (core, log) = try focused(on: 10)
        core.timings.monitorSettleDelay = .milliseconds(100)
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.state.settling.focus?.window == WindowID(10))
        core.execute("load_profile", args: [.string("solo")])
        #expect(core.state.settling == SettlingReading())
        #expect(!log.lines.contains { $0.contains("unplug focus: Space") })
    }

    /// The restore follow (#3191) pays inside the choice and marks
    /// the reading; `RestoreFollowTests` holds the mark's writer.
    @Test("a restore follow paid during the settle outranks it")
    func restoreFollowOutranks() async throws {
        let (core, log) = try focused(on: 10)
        core.timings.monitorSettleDelay = .milliseconds(100)
        core.handle(.displaysChanged([desk.builtIn]))
        core.state.settling.restoreFollowed = true
        await core.deferred.task(for: .monitorSettle)?.value
        #expect(!log.lines.contains { $0.contains("unplug focus: Space") })
    }

    @Test("a sticky focus owes no follow")
    func stickyOwesNothing() throws {
        let (core, log) = try focused(on: 10)
        var window = try #require(core.state.windows[WindowID(10)])
        window.stickyScope = .global
        core.state.windows.upsert(window)
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(!log.lines.contains { $0.contains("unplug focus: Space") })
    }
}

private final class Log {
    var lines: [String] = []
}

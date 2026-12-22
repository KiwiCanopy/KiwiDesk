import AppKit
import Testing

@testable import KiwiDeskCore

/// KiwiHub's ⌘W on a window whose Desktop no screen shows (#3951):
/// it closes through the element KiwiDesk kept, and the entry goes
/// with the window rather than at the next census.
@Suite("KiwiHub closes a window on a hidden Desktop (#3951)", .serialized)
@MainActor
struct JumpActAwayTests {
    private static let pid: pid_t = 900_100
    private static let id = WindowID(7)
    private static let target = JumpActTarget.window(id, pid: pid)

    private func makeCore(kept: Bool = true, isUp: Bool = true) -> KiwiCore {
        let core = makeTestCore()
        // On the core, never process-wide: a test here awaits, and a
        // global would reach every suite run meanwhile (#4171).
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedMainUUID = "UUID-A"
        core.desktopMemory.readDisplayUUID = { id in
            id == DisplayID(1) ? "UUID-A" : "UUID-B"
        }
        core.state.awayWindows[Self.id] = AwayWindow(
            id: Self.id,
            pid: Self.pid,
            appName: "Notes",
            appBundleID: "app.test.notes",
            title: "",
            nativeSpace: 11
        )
        core.state.awayWindows[Self.id]?.isUp = isUp
        if kept {
            core.eventLoop.awayElements.noteRelease(
                Self.id,
                AXUIElementCreateApplication(Self.pid)
            )
            core.eventLoop.awayElements.keep(Self.id, away: [Self.id])
        }
        return core
    }

    @Test("the kept element closes it, by the window's own id")
    func closesThroughTheElement() {
        let core = makeCore()
        var closed: [(AXUIElement, WindowID)] = []
        core.windowActions.closeAway = {
            closed.append(($0, $1))
            $2(true)
        }
        var refused = 0
        #expect(core.jumpActRefusal(.close, on: Self.target) == nil)
        core.jumpClose(Self.target) { refused += 1 }
        #expect(closed.map(\.1) == [Self.id])
        #expect(
            closed.first?.0 as AnyObject?
                === core.awayElement(of: Self.id) as AnyObject?
        )
        #expect(refused == 0)
        core.windowActions.closeAway = { $2(false) }
        core.jumpClose(Self.target) { refused += 1 }
        #expect(refused == 1)
    }

    @Test(
        "without a kept element, or parked, it is closed from there",
        arguments: [(false, true), (true, false)]
    )
    func refusesElsewhere(kept: Bool, isUp: Bool) {
        let core = makeCore(kept: kept, isUp: isUp)
        var presses = 0
        core.windowActions.closeAway = { _, _, _ in presses += 1 }
        core.windowActions.closeUntracked = { _, _, _ in presses += 1 }
        #expect(core.jumpActRefusal(.close, on: Self.target) == .otherDesktop)
        core.jumpClose(Self.target) {}
        #expect(presses == 0)
    }

    /// The panel asks while it settles its presses, so the answer
    /// itself emits nothing; the one check slot prunes (#2660).
    @Test("a closed window's entry goes through the one check")
    func landsThroughTheCheck() async {
        let core = makeCore()
        defer {
            core.deferred.cancelAll()
            core.eventLoop.stop()
        }
        #expect(core.eventLoop.beginScan())
        core.eventLoop.scanChunk(budget: nil)
        core.deferred.sleep = { _ in }
        // A save question keeps it: the app has not closed it.
        for reading in [WindowSpaceReading.hosted(11), .unavailable] {
            core.desktopMemory.readWindowSpace = { _ in reading }
            #expect(!core.jumpActLanded(.close, on: Self.target))
            #expect(!core.deferred.isScheduled(.awayDestroyCheck))
        }
        core.desktopMemory.readWindowSpace = { _ in .gone }
        #expect(!core.jumpActLanded(.close, on: Self.target))
        #expect(core.state.awayWindows[Self.id] != nil)
        await core.deferred.task(for: .awayDestroyCheck)?.value
        #expect(core.state.awayWindows[Self.id] == nil)
        #expect(core.jumpActLanded(.close, on: Self.target))
    }
}

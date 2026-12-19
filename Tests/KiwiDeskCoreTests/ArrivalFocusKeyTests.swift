import Foundation
import Testing

@testable import KiwiDeskCore

/// A new window's focus read keeps its own slot (#3971): keyed with
/// an app switch's read, a second switch read asked while the
/// arrival's waits replaces it, and the window is never counted as
/// used. Driven from the arrival, so the call site's choice of key is
/// held with the coalescer's.
@Suite("A new window's focus read keeps its own slot (#3971)")
@MainActor
struct ArrivalFocusKeyTests {
    private typealias Fixture = BackgroundArrivalFocusTests

    @MainActor
    private final class Pump {
        var work: [@Sendable () -> Void] = []
    }

    @Test("a switch read asked behind the arrival does not replace it")
    func arrivalKeepsItsSlot() {
        let pid: pid_t = 900_607
        let pump = Pump()
        let core = Fixture.makeCore()
        core.boot.reachedReady = true
        core.rememberHonoredFocus(WindowID(1))
        core.eventLoop.axReads.dispatchOverride = { _, work in
            pump.work.append(work)
        }
        core.eventLoop.axReads.deliver = { answer in
            MainActor.assumeIsolated { answer() }
        }
        core.eventLoop.shadows.focusedWindow = { _ in WindowID(7) }
        core.eventLoop.lastActivePid = pid
        // A switch read in flight, the arrival, another switch read.
        core.eventLoop.requestFocusedWindowID(pid: pid) { _ in }
        Fixture.arrive(7, pid: pid, bundleID: Fixture.other, on: core)
        core.eventLoop.requestFocusedWindowID(pid: pid) { _ in }
        var turns = 0
        while !pump.work.isEmpty, turns < 10 {
            pump.work.removeFirst()()
            turns += 1
        }
        #expect(turns > 1, "the reads were queued, not run inline")
        #expect(
            core.state.focusRecencyRank(of: WindowID(7))
                > core.state.focusRecencyRank(of: WindowID(1))
        )
    }
}

import Foundation
import Testing

@testable import KiwiDeskCore

/// A new window's focus read is keyed apart from an activation's
/// (#3971): coalesced with it, an activation read asked while the
/// arrival's waits would replace it, and the arrival would never
/// stamp the window as used.
@Suite("A new window's focus read keeps its own slot (#3971)")
@MainActor
struct ArrivalFocusKeyTests {
    @MainActor
    private final class Pump {
        var work: [@Sendable () -> Void] = []
    }

    @Test("an activation read asked behind it does not replace it")
    func arrivalKeepsItsSlot() {
        let pump = Pump()
        let loop = EventLoop()
        loop.axReads.deliver = { work in
            MainActor.assumeIsolated { work() }
        }
        loop.axReads.dispatchOverride = { _, work in
            pump.work.append(work)
        }
        loop.shadows.focusedWindow = { _ in WindowID(5) }
        let pid: pid_t = 900_871
        var answered: [String] = []
        // One activation read in flight, then the arrival, then
        // another activation read before the first lands.
        loop.requestFocusedWindowID(pid: pid) { _ in
            answered.append("switch")
        }
        loop.requestFocusedWindowID(pid: pid, arriving: true) { _ in
            answered.append("arrival")
        }
        loop.requestFocusedWindowID(pid: pid) { _ in
            answered.append("switch")
        }
        var turns = 0
        while !pump.work.isEmpty, turns < 10 {
            pump.work.removeFirst()()
            turns += 1
        }
        #expect(answered.contains("arrival"))
        #expect(answered.filter { $0 == "switch" }.count == 2)
    }
}

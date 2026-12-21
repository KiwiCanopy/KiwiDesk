import AppKit
import CoreGraphics
import Foundation
import Testing
import os

@testable import KiwiDeskCore

/// The #677 settle probe is single-flight per window (#4139): a
/// burst of instant asks — a hold-glide's frames over an app that
/// lags behind them — owes one read after its last ask, since every
/// read answers the newest ask and two reads of one stale frame would
/// confirm a bound the app never had.
@Suite("Settle probe single-flight (#4139)", .serialized)
@MainActor
struct SizeBoundProbeFlightTests {
    private let w = WindowID(1)
    private let burst = 6

    @MainActor
    private final class Probe {
        var owed: [@MainActor () -> Void] = []
        var delays: [TimeInterval] = []
        let count = OSAllocatedUnfairLock(initialState: 0)
        var reads: Int { count.withLock { $0 } }
        /// Runs what is owed now, leaving what those runs schedule.
        func drain() {
            let due = owed
            owed = []
            for work in due { work() }
        }
    }

    /// A monocle window whose app answers `answer` to every read,
    /// with the probe's schedule recorded rather than run.
    private func makeCore(
        probe: Probe,
        answer: @escaping (CGRect) -> CGRect
    ) throws -> (KiwiCore, target: CGRect) {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1000, height: 800)
        }
        core.tiler.animation.isEnabled = false
        core.tiler.animation.apply = { _, _, _ in }
        core.state.workspaces.setMode(SpaceID(1), .monocle)
        core.state.apply(
            .windowCreated(ManagedWindow(id: w, pid: 1, appName: "App"))
        )
        let target = try #require(
            core.tiler.calculatedFrames(state: core.state)[w]
        )
        core.sizeBoundProbes.schedule = { delay, work in
            probe.delays.append(delay)
            probe.owed.append(work)
        }
        let frame = answer(target)
        let count = probe.count
        core.eventLoop.axReads.reader = { _ in
            count.withLock { $0 += 1 }
            return frame
        }
        core.eventLoop.axReads.deliver = { work in
            MainActor.assumeIsolated { work() }
        }
        core.eventLoop.axReads.dispatchOverride = { _, work in work() }
        core.eventLoop.elements[1] = [w: AXUIElementCreateSystemWide()]
        return (core, target)
    }

    /// The burst: each ask schedules its probe, as an instant
    /// layout write does through `onInstantLayoutAsk` (the fixture
    /// writes through `animation.apply`, which owes none itself).
    private func ask(_ core: KiwiCore) {
        for _ in 0..<burst {
            core.retile()
            core.scheduleSizeBoundProbe(w)
        }
    }

    /// The app still shows a frame from before the burst.
    private func stale(_ target: CGRect) -> CGRect {
        CGRect(
            origin: target.origin,
            size: CGSize(width: 715, height: target.height)
        )
    }

    @Test("A burst of asks owes one read, which only seeds")
    func burstOwesOneRead() throws {
        guard NSScreen.main != nil else { return }
        let probe = Probe()
        let (core, _) = try makeCore(probe: probe, answer: stale)
        ask(core)
        #expect(probe.owed.count == burst)
        probe.drain()
        #expect(probe.reads == 1)
        #expect(core.tiler.candidateSizeBound(for: w) != nil)
        #expect(core.tiler.sizeBound(for: w) == nil)
    }

    /// A real maximum is still learned once the burst ends: the one
    /// read seeds and re-asks, and the re-ask's own read confirms.
    @Test("A refusal past the burst is still learned")
    func refusalPastTheBurstIsLearned() throws {
        guard NSScreen.main != nil else { return }
        let probe = Probe()
        let (core, _) = try makeCore(probe: probe, answer: stale)
        ask(core)
        probe.drain()
        #expect(core.tiler.sizeBound(for: w) == nil)
        // The re-ask's own instant write schedules its probe.
        core.scheduleSizeBoundProbe(w)
        probe.drain()
        #expect(probe.reads == 2)
        #expect(core.tiler.sizeBound(for: w) != nil)
    }

    /// The read never overtakes our own unsent writes (#4139): a
    /// probe due while a frame block is in flight re-arms unread.
    @Test("A probe waits for the window's writes to return")
    func probeWaitsForWrites() throws {
        guard NSScreen.main != nil else { return }
        let probe = Probe()
        let (core, _) = try makeCore(probe: probe, answer: stale)
        let inFlight = core.tiler.applier.inFlight
        core.retile()
        inFlight.begin(w)
        core.scheduleSizeBoundProbe(w)
        probe.drain()
        probe.drain()
        #expect(probe.reads == 0)
        #expect(probe.owed.count == 1)
        inFlight.end(w)
        probe.drain()
        #expect(probe.reads == 1)
    }

    /// The grace runs from the last write's return: a probe due
    /// sooner re-arms for the rest of it, unread.
    @Test("A probe waits out the grace past the last write")
    func probeWaitsOutTheGrace() throws {
        guard NSScreen.main != nil else { return }
        let probe = Probe()
        let (core, _) = try makeCore(probe: probe, answer: stale)
        let now = OSAllocatedUnfairLock<TimeInterval>(initialState: 100)
        let applier = core.tiler.applier
        applier.clock = { now.withLock { $0 } }
        core.retile()
        core.scheduleSizeBoundProbe(w)
        applier.recent.record(w, now: 100)
        now.withLock { $0 = 100.2 }
        probe.drain()
        #expect(probe.reads == 0)
        let rest = KiwiCore.sizeBoundProbeGraceSeconds - 0.2
        #expect(abs((probe.delays.last ?? 0) - rest) < 0.001)
        now.withLock { $0 = 100.7 }
        probe.drain()
        #expect(probe.reads == 1)
    }

    /// A hung app teaches nothing: past the cap the probe gives up
    /// unread rather than reading a frame our asks never reached.
    @Test("A probe behind a hung app gives up unread")
    func hungAppGivesUp() throws {
        guard NSScreen.main != nil else { return }
        let probe = Probe()
        let (core, _) = try makeCore(probe: probe, answer: stale)
        core.retile()
        core.tiler.applier.inFlight.begin(w)
        core.scheduleSizeBoundProbe(w)
        for _ in 0...KiwiCore.sizeBoundProbeMaxRearms { probe.drain() }
        #expect(probe.owed.isEmpty)
        #expect(probe.reads == 0)
        #expect(core.tiler.candidateSizeBound(for: w) == nil)
    }

    @Test("An app that caught up seeds nothing")
    func caughtUpAppSeedsNothing() throws {
        guard NSScreen.main != nil else { return }
        let probe = Probe()
        let (core, _) = try makeCore(probe: probe) { $0 }
        ask(core)
        #expect(probe.owed.count == burst)
        probe.drain()
        #expect(probe.reads == 1)
        #expect(core.tiler.candidateSizeBound(for: w) == nil)
        #expect(core.tiler.sizeBound(for: w) == nil)
    }
}

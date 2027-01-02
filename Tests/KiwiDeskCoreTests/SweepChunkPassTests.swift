import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A chunk of the startup sweep lays the desk out only where a retile
/// was skipped while the sweep ran. Each door that skips one is
/// driven; a chunk that found nothing is the control.
@Suite("Startup sweep chunk passes")
@MainActor
struct SweepChunkPassTests {
    private func makeCore() -> (core: KiwiCore, meter: WorkMeter) {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1600, height: 900)
        }
        core.tiler.animation.isEnabled = false
        core.handle(
            .windowCreated(
                ManagedWindow(id: WindowID(1), pid: 1, appName: "A")
            )
        )
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        core.defersEventRetiles = true
        return (core, meter)
    }

    private func passes(_ meter: WorkMeter) -> Int {
        meter.snapshot(reset: false).counts.retiles
    }

    @Test("a chunk that found nothing lays nothing out")
    func idleChunkRunsNoPass() {
        let (core, meter) = makeCore()
        core.foldSweepChunk()
        #expect(passes(meter) == 0)
        #expect(core.defersEventRetiles)
    }

    @Test("a chunk that found a window lays out once")
    func arrivalRunsOnePass() {
        let (core, meter) = makeCore()
        core.handle(
            .windowCreated(
                ManagedWindow(id: WindowID(2), pid: 1, appName: "B")
            )
        )
        #expect(passes(meter) == 0)
        core.foldSweepChunk()
        #expect(passes(meter) == 1)
        #expect(core.defersEventRetiles)
        // The next chunk owes nothing.
        core.foldSweepChunk()
        #expect(passes(meter) == 1)
    }

    @Test("a resize nobody asked for is corrected by its chunk")
    func resizeRunsOnePass() {
        let (core, meter) = makeCore()
        core.correctUnsolicitedResize(
            WindowID(1),
            frame: CGRect(x: 0, y: 0, width: 300, height: 300)
        )
        #expect(passes(meter) == 0)
        core.foldSweepChunk()
        #expect(passes(meter) == 1)
    }

    @Test("a screen change that settled is laid out by its chunk")
    func screenChangeRunsOnePass() {
        let (core, meter) = makeCore()
        core.settleMonitorChange()
        let settled = passes(meter)
        #expect(core.deferredEventRetile)
        core.foldSweepChunk()
        #expect(passes(meter) == settled + 1)
    }
}

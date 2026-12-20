import ApplicationServices
import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// The frame queues' AX writes and reads are counted where they
/// are made (`FrameWriter.live`, #1508, #4060), into the meter the
/// engine hands its writer. The live writer is driven on the
/// system-wide element, which answers no window attribute, so each
/// call fails fast without messaging an app.
@Suite("Frame-queue AX calls are counted")
@MainActor
struct FrameWriteCountTests {
    private let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

    /// A clock the counted call itself moves, so each span is the
    /// length the test gives it.
    private final class HandClock: @unchecked Sendable {
        private let lock = NSLock()
        private var nanos: UInt64 = 1
        func read() -> UInt64 { lock.withLock { nanos } }
        func advance(ms: UInt64) {
            lock.withLock { nanos += ms * 1_000_000 }
        }
    }

    @Test("A frame write and read count with their span")
    func meterCounts() {
        let clock = HandClock()
        let m = WorkMeter(now: { clock.read() })
        m.frameAX(\.frameWrites) { clock.advance(ms: 5) }
        m.frameAX(\.frameWrites) { clock.advance(ms: 1) }
        let read = m.frameAX(\.frameReads) {
            clock.advance(ms: 2)
            return 7
        }
        m.add(\.queuedJobs)
        let c = m.snapshot(reset: false).counts
        #expect(read == 7)
        #expect(c.frameWrites == 2)
        #expect(c.frameWriteNanos == 6_000_000)
        // The longest span, not the last one.
        #expect(c.frameWriteMaxNanos == 5_000_000)
        #expect(c.frameReads == 1)
        #expect(c.frameReadNanos == 2_000_000)
        // An injected meter reports them: they count into it.
        guard case .object(let r) = m.report(reset: false) else {
            Issue.record("report is not an object")
            return
        }
        #expect(r["frame_ax_writes"] == .number(2))
        #expect(r["frame_ax_write_us_mean"] == .number(3000))
        #expect(r["frame_ax_write_ms_max"] == .number(5))
        #expect(r["frame_ax_reads"] == .number(1))
        #expect(r["frame_enhanced_ui_writes"] == .number(0))
        #expect(r["frame_ax_writes_per_job"] == .number(2))
    }

    @Test("The live writer counts every AX call it makes")
    func liveWriterCounts() {
        let m = WorkMeter()
        let live = FrameWriter.live(meter: m)
        let element = AXUIElementCreateSystemWide()
        live.setFrame(rect, element)
        #expect(m.snapshot(reset: true).counts.frameWrites == 3)
        live.setPosition(.zero, element)
        live.setSize(rect.size, element)
        _ = live.frame(element)
        _ = live.sizeSettable(element)
        _ = live.windowID(element)
        live.writeEUI(-1, true)
        let c = m.snapshot(reset: false).counts
        #expect(c.frameWrites == 2)
        #expect(c.frameReads == 3)
        #expect(c.frameEnhancedUIWrites == 1)
    }

    @Test("The engine's meter is the one its writer counts into")
    func meterReachesTheWriter() {
        let core = makeTestCore()
        let m = WorkMeter()
        core.tiler.meter = m
        core.tiler.applier.writer.setPosition(
            .zero,
            AXUIElementCreateSystemWide()
        )
        #expect(m.snapshot(reset: false).counts.frameWrites == 1)
    }
}

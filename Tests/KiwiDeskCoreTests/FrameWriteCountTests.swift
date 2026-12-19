import AppKit
import ApplicationServices
import CoreGraphics
import Testing
import os

@testable import KiwiDeskCore

/// The frame queues' AX writes are counted where they are made
/// (`FrameWriter.live`, #1508), and a mid-flight frame whose
/// origin did not move writes its size alone. The applier's
/// element is the test process's own, so its blocks ride the main
/// queue and `drain` waits them out; the writer records instead
/// of messaging.
@Suite("Frame writes are counted and spare the origin", .serialized)
@MainActor
struct FrameWriteCountTests {
    private let w1 = WindowID(1)
    private let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

    private final class Log: Sendable {
        let calls = OSAllocatedUnfairLock<[String]>(initialState: [])
        func add(_ call: String) { calls.withLock { $0.append(call) } }
        var all: [String] { calls.withLock { $0 } }
    }

    private final class StepClock: @unchecked Sendable {
        private let lock = NSLock()
        private var ticks: UInt64 = 0
        func read() -> UInt64 {
            lock.withLock {
                ticks += 1_000_000
                return ticks
            }
        }
    }

    private func meter() -> WorkMeter {
        let clock = StepClock()
        return WorkMeter(now: { clock.read() })
    }

    private func writer(_ log: Log) -> FrameWriter {
        FrameWriter(
            setFrame: { _, _ in log.add("frame") },
            setPosition: { _, _ in log.add("position") },
            writeEUI: { _, _ in },
            setSize: { _, _ in log.add("size") }
        )
    }

    private func applier(_ log: Log) -> FrameApplier {
        let applier = FrameApplier()
        let element = AXUIElementCreateApplication(getpid())
        applier.elementProvider = { _ in element }
        applier.writer = writer(log)
        return applier
    }

    private func drain() async {
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
    }

    @Test("A frame write and read count with their span")
    func meterCounts() {
        let m = meter()
        m.frameAX(\.frameWrites) {}
        m.frameAX(\.frameWrites) {}
        let read = m.frameAX(\.frameReads) { 7 }
        m.add(\.queuedJobs)
        let c = m.snapshot(reset: false).counts
        #expect(read == 7)
        #expect(c.frameWrites == 2)
        #expect(c.frameWriteNanos == 2_000_000)
        #expect(c.frameWriteMaxNanos == 1_000_000)
        #expect(c.frameReads == 1)
        #expect(c.frameReadNanos == 1_000_000)
        guard
            case .object(let r) = m.report(reset: false, countsAX: true)
        else {
            Issue.record("report is not an object")
            return
        }
        #expect(r["frame_ax_writes"] == .number(2))
        #expect(r["frame_ax_write_us_mean"] == .number(1000))
        #expect(r["frame_ax_reads"] == .number(1))
        #expect(r["frame_ax_writes_per_job"] == .number(2))
    }

    /// The system-wide element answers no window attribute, so
    /// each call fails fast without messaging an app.
    @Test("The live writer counts every AX call it makes")
    func liveWriterCounts() {
        let m = meter()
        let live = FrameWriter.live(meter: m)
        let element = AXUIElementCreateSystemWide()
        live.setFrame(rect, element)
        #expect(m.snapshot(reset: true).counts.frameWrites == 3)
        live.setPosition(.zero, element)
        live.setSize(rect.size, element)
        _ = live.frame(element)
        live.writeEUI(-1, true)
        let c = m.snapshot(reset: false).counts
        #expect(c.frameWrites == 2)
        #expect(c.frameReads == 1)
        #expect(c.frameEUIWrites == 1)
    }

    @Test("A size-only frame writes the size alone")
    func sizeOnlyWritesSize() async {
        let log = Log()
        let applier = applier(log)
        applier.apply(w1, rect, setSize: true, sizeOnly: true)
        await drain()
        #expect(log.all == ["size"])
    }

    @Test("A size-only frame merged with a move writes the whole frame")
    func mergeKeepsTheMove() async {
        for moveFirst in [true, false] {
            let log = Log()
            let applier = applier(log)
            let moved = rect.offsetBy(dx: 10, dy: 0)
            if moveFirst {
                applier.apply(w1, moved, setSize: false)
                applier.apply(w1, moved, setSize: true, sizeOnly: true)
            } else {
                applier.apply(w1, rect, setSize: true, sizeOnly: true)
                applier.apply(w1, moved, setSize: true)
            }
            await drain()
            #expect(log.all == ["frame"])
        }
    }

    @Test("The engine's size-only frames reach the applier")
    func engineWiring() async {
        let core = makeTestCore()
        let log = Log()
        let element = AXUIElementCreateApplication(getpid())
        core.tiler.elementProvider = { _ in element }
        core.tiler.applier.writer = writer(log)
        let sizeOnly = core.tiler.animation.applySizeOnly
        #expect(sizeOnly != nil)
        sizeOnly?(w1, rect)
        await drain()
        #expect(log.all == ["size"])
    }

    /// Drives one animation and returns each frame it issued,
    /// tagged by door; nil where no screen is available.
    private func issued(
        from: CGRect,
        to: CGRect
    ) -> [(door: String, frame: CGRect)]? {
        guard let screen = NSScreen.main,
            let display = screen.kiwiDisplayID
        else { return nil }
        let engine = AnimationEngine()
        var out: [(door: String, frame: CGRect)] = []
        engine.apply = { _, frame, setSize in
            out.append((setSize ? "sized" : "moved", frame))
        }
        engine.applySizeOnly = { _, frame in out.append(("size", frame)) }
        engine.animate(window: w1, on: screen, from: from, to: to)
        for _ in 0..<600 where engine.activeCount > 0 {
            engine.tick(display: display, dt: 1.0 / 60.0)
        }
        return out
    }

    @Test(
        "A growth that keeps its origin writes size alone mid-flight",
        .enabled(if: NSScreen.main != nil)
    )
    func anchoredGrowthIsSizeOnly() throws {
        let to = CGRect(x: 0, y: 0, width: 400, height: 300)
        let frames = try #require(issued(from: rect, to: to))
        #expect(frames.first?.door == "sized")
        #expect(frames.contains { $0.door == "size" })
        // The settle frame is a whole write, always.
        #expect(frames.last?.door == "sized")
        #expect(frames.last?.frame == to)
    }

    @Test(
        "A frame that moves never writes size alone",
        .enabled(if: NSScreen.main != nil)
    )
    func movingFrameIsWhole() throws {
        let to = CGRect(x: 300, y: 200, width: 400, height: 300)
        let frames = try #require(issued(from: rect, to: to))
        var last: CGRect?
        for f in frames {
            if f.door == "size" { #expect(last?.origin == f.frame.origin) }
            last = f.frame
        }
    }
}

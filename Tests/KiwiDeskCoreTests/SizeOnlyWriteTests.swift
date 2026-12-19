import AppKit
import ApplicationServices
import CoreGraphics
import Testing
import os

@testable import KiwiDeskCore

/// A mid-flight sized frame at the origin the applier last queued
/// for its window writes its size alone (#4060); every other write
/// is whole. The applier's element is the test process's own, so
/// its blocks ride the main queue and `drain` waits them out; the
/// writer records instead of messaging.
@Suite("A spring frame that keeps its origin writes its size alone")
@MainActor
struct SizeOnlyWriteTests {
    private let w1 = WindowID(1)
    private let rect = CGRect(x: 0, y: 0, width: 100, height: 100)
    private var grown: CGRect { CGRect(x: 0, y: 0, width: 140, height: 100) }

    private final class Log: Sendable {
        let calls = OSAllocatedUnfairLock<[String]>(initialState: [])
        func add(_ call: String) { calls.withLock { $0.append(call) } }
        func reset() { calls.withLock { $0 = [] } }
        var all: [String] { calls.withLock { $0 } }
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

    /// Queues `rect` whole for an animating window, so the applier
    /// holds its origin.
    private func seeded(_ log: Log) async -> FrameApplier {
        let applier = applier(log)
        applier.beginAnimating(w1)
        applier.apply(w1, rect, setSize: true)
        await drain()
        log.reset()
        return applier
    }

    @Test("A flight frame at the last origin writes its size alone")
    func sizeAlone() async {
        let log = Log()
        let applier = await seeded(log)
        applier.apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["size"])
    }

    @Test("A flight frame with no write before it is whole")
    func firstFrameIsWhole() async {
        let log = Log()
        applier(log).apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    @Test("A flight frame that keeps its size writes the position")
    func unsizedFlightMoves() async {
        let log = Log()
        let applier = await seeded(log)
        applier.apply(w1, rect, write: .move)
        await drain()
        #expect(log.all == ["position"])
    }

    @Test("A size-only frame merged with a move writes the whole frame")
    func mergeKeepsTheMove() async {
        let moved = grown.offsetBy(dx: 10, dy: 0)
        for moveFirst in [true, false] {
            let log = Log()
            let applier = await seeded(log)
            if moveFirst {
                applier.apply(w1, moved, setSize: false)
                applier.apply(w1, moved, write: .flight)
            } else {
                applier.apply(w1, grown, write: .flight)
                applier.apply(w1, moved, setSize: false)
            }
            await drain()
            #expect(log.all == ["frame"], "move first: \(moveFirst)")
        }
    }

    @Test("An instant write leaves the next flight frame whole")
    func instantClearsTheOrigin() async {
        let log = Log()
        let applier = await seeded(log)
        applier.applyInstant(w1, rect, setSize: true)
        await drain()
        log.reset()
        applier.apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    @Test("A frame with no element leaves the next one whole")
    func droppedFrameClearsTheOrigin() async {
        let log = Log()
        let applier = await seeded(log)
        let element = AXUIElementCreateApplication(getpid())
        // At the next frame's origin, so a recorded drop would match.
        applier.elementProvider = { _ in nil }
        applier.apply(w1, rect, setSize: false)
        applier.elementProvider = { _ in element }
        applier.apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    @Test("An animation's end leaves the next flight frame whole")
    func endClearsTheOrigin() async {
        let log = Log()
        let applier = await seeded(log)
        applier.endAnimating(w1)
        applier.apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    /// The bottom edge of the first screen refuses a shrink while a
    /// second screen sits past it (#2894): the band write stays.
    @Test("A flight frame ending in an edge band writes through it")
    func bandKeepsItsWrite() async {
        let log = Log()
        let applier = applier(log)
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
        applier.screenFrames = {
            [screen, screen.offsetBy(dx: 1000, dy: 800)]
        }
        let low = CGRect(x: 0, y: 500, width: 100, height: 300)
        applier.beginAnimating(w1)
        applier.apply(w1, low, setSize: true)
        await drain()
        log.reset()
        let taller = CGRect(x: 0, y: 500, width: 140, height: 300)
        #expect(applier.edgeBand(taller, setSize: true) != nil)
        applier.apply(w1, taller, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    @Test("A held flight frame lands whole and leaves the next whole")
    func heldWriteIsWhole() async throws {
        let log = Log()
        let applier = await seeded(log)
        applier.holdWrites([w1], for: 0.05)
        applier.apply(w1, grown, write: .flight)
        // A generous guard, never a tight deadline (#344).
        for _ in 0..<500 where log.all.isEmpty {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(log.all == ["frame"])
        log.reset()
        let wider = CGRect(x: 0, y: 0, width: 180, height: 100)
        applier.apply(w1, wider, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    @Test("The engine's flight frames reach the applier")
    func engineWiring() async {
        let core = makeTestCore()
        let log = Log()
        let element = AXUIElementCreateApplication(getpid())
        core.tiler.elementProvider = { _ in element }
        core.tiler.applier.writer = writer(log)
        var tee: [CGRect] = []
        core.tiler.onFrameApplied = { _, frame in tee.append(frame) }
        core.tiler.applier.beginAnimating(w1)
        core.tiler.animation.apply(w1, rect, .whole)
        await drain()
        core.tiler.animation.apply(w1, grown, .flight)
        await drain()
        #expect(log.all == ["frame", "size"])
        #expect(tee == [rect, grown])
    }

    @Test("A whole frame at the last origin stays whole")
    func wholeAtTheOriginIsWhole() async {
        // The Bool form is the seam many suites drive, so it is held
        // to `.whole` as the enum is.
        for viaBool in [false, true] {
            let log = Log()
            let applier = await seeded(log)
            if viaBool {
                applier.apply(w1, grown, setSize: true)
            } else {
                applier.apply(w1, grown, write: .whole)
            }
            await drain()
            #expect(log.all == ["frame"], "via Bool: \(viaBool)")
        }
    }

    @Test("A whole write to a window not animating records no origin")
    func unanimatedRecordsNothing() async {
        let log = Log()
        let applier = applier(log)
        applier.apply(w1, rect, setSize: true)
        await drain()
        log.reset()
        applier.apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    /// A size-led write may stop short of its origin (#2981), so
    /// the run's end leaves the next flight frame whole.
    @Test("A size-led write records no origin")
    func leadRecordsNothing() async {
        let log = Log()
        let applier = applier(log)
        applier.beginAnimating(w1)
        applier.sizeLedRuns[w1] = SizeLedRun(anchor: rect, pressed: false)
        applier.apply(w1, rect, setSize: true)
        await drain()
        applier.sizeLedRuns[w1] = nil
        log.reset()
        applier.apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    @Test("An away write leaves the next flight frame whole")
    func awayClearsTheOrigin() async {
        let log = Log()
        let applier = await seeded(log)
        let element = AXUIElementCreateApplication(getpid())
        applier.writeAway(w1, rect, element, getpid()) { _ in }
        await drain()
        await drain()
        log.reset()
        applier.apply(w1, grown, write: .flight)
        await drain()
        #expect(log.all == ["frame"])
    }

    /// Drives one animation on a pinned display id, with no screen
    /// read (tests.md), and returns each frame it issued.
    private func issued(
        from: CGRect,
        to: CGRect
    ) -> [(write: FrameWrite, frame: CGRect)] {
        let display = DisplayID(1)
        let engine = AnimationEngine()
        var out: [(write: FrameWrite, frame: CGRect)] = []
        engine.apply = { _, frame, write in out.append((write, frame)) }
        engine.animations[display] = [
            w1: FrameAnimation(
                from: from,
                to: to,
                spring: Spring(response: 0.35, dampingFraction: 0.85)
            )
        ]
        for _ in 0..<600 where engine.activeCount > 0 {
            engine.tick(display: display, dt: 1.0 / 60.0)
        }
        return out
    }

    @Test("A growth is flight frames and a whole settle")
    func growthIsFlight() {
        let to = CGRect(x: 0, y: 0, width: 400, height: 300)
        let frames = issued(from: rect, to: to)
        #expect(frames.dropLast().contains { $0.write == .flight })
        #expect(!frames.dropLast().contains { $0.write == .whole })
        #expect(frames.last?.write == .whole)
        #expect(frames.last?.frame == to)
    }

    @Test("A frame that keeps its size is a move")
    func slideIsMove() {
        let to = rect.offsetBy(dx: 300, dy: 200)
        let frames = issued(from: rect, to: to)
        // The first tick holds no size yet, so it writes one.
        #expect(frames.count > 2)
        #expect(
            frames.dropFirst().dropLast().allSatisfy { $0.write == .move }
        )
        #expect(frames.last?.write == .whole)
    }
}

import ApplicationServices
import CoreGraphics
import Foundation
import Testing
import os

@testable import KiwiDeskCore

/// A hold-glide's frame writes are latest-wins per window (#3997):
/// over a stalled app queue a run of glide frames leaves one waiting
/// set per window, which writes the newest frame. Every element is
/// the test process's own, so each block rides the main queue, which
/// stays stalled until `drain`.
@Suite("Hold-glide writes are latest-wins (#3997)", .serialized)
@MainActor
struct GlideLatestWinsTests {
    private static let dt = 1.0 / 60
    private static let frames = 20

    private final class Log: Sendable {
        private let frames = OSAllocatedUnfairLock<[CGRect]>(
            initialState: []
        )
        func add(_ frame: CGRect) { frames.withLock { $0.append(frame) } }
        func clear() { frames.withLock { $0 = [] } }
        var written: [CGRect] { frames.withLock { $0 } }
    }

    private struct Glide {
        let fixture: HoldGlideFixture
        let meter: WorkMeter
        let log: Log
        var counts: WorkMeter.Counts { meter.snapshot(reset: false).counts }
        @MainActor func target(_ id: UInt32) -> CGRect? {
            fixture.core.tiler.recentInstantTarget(WindowID(id))
        }
    }

    /// A glide of `body` under way, its press's own spring ended,
    /// its writes landed and the meter at zero.
    private func glide(
        _ body: String,
        seed: (HoldGlideFixture) -> Void
    ) async throws -> Glide {
        let fixture = try HoldGlideFixture(body: body)
        seed(fixture)
        let log = Log()
        let meter = WorkMeter()
        let tiler = fixture.core.tiler
        let element = AXUIElementCreateApplication(getpid())
        tiler.elementProvider = { _ in element }
        tiler.applier.ownWindowMove = { _, _, _ in false }
        tiler.applier.writer = FrameWriter(
            setFrame: { frame, _ in log.add(frame) },
            setPosition: { _, _ in },
            writeEUI: { _, _ in },
            setSize: { _, _ in }
        )
        tiler.meter = meter
        fixture.registrar.press(keyCode: fixture.combo.keyCode)
        try fixture.beginGlide()
        tiler.animation.cancelAll(snapToTargets: false)
        await drain()
        _ = meter.snapshot(reset: true)
        log.clear()
        return Glide(fixture: fixture, meter: meter, log: log)
    }

    /// Every block queued so far has run: the main queue is serial.
    private func drain() async {
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
    }

    @Test("A tiled glide leaves one waiting set per window")
    func tiledResizeCoalesces() async throws {
        let glide = try await glide(#"KiwiDesk.resize("x", 50)"#) {
            $0.seedBspPair()
        }
        for _ in 0..<Self.frames { try glide.fixture.frame(Self.dt) }
        let last = try #require(glide.target(1))
        await drain()
        #expect(glide.counts.queuedJobs <= 2)
        #expect(glide.counts.framesCoalesced >= Self.frames)
        #expect(glide.log.written.contains(last))
    }

    @Test(
        "A floating glide leaves one waiting set",
        arguments: [
            #"KiwiDesk.resize("x", 50)"#,
            #"KiwiDesk.move_floating("x", 10)"#,
        ]
    )
    func floatingGlideCoalesces(body: String) async throws {
        let glide = try await glide(body) { $0.seedFloating() }
        for _ in 0..<Self.frames { try glide.fixture.frame(Self.dt) }
        let last = try #require(glide.target(1))
        await drain()
        #expect(glide.counts.queuedJobs == 1)
        #expect(glide.counts.framesCoalesced == Self.frames - 1)
        // The float resize writes its origin from the app's answer
        // to the size (#2981), so its frame is no `setFrame`.
        if body.contains("move_floating") {
            #expect(glide.log.written == [last])
        }
    }

    /// The waiting set's own resend is stale once a newer frame
    /// merged into it, so the merged frame schedules one (#2187).
    @Test("A frame merged into a waiting set keeps its resend")
    func mergedFrameKeepsItsResend() async throws {
        let glide = try await glide(#"KiwiDesk.move_floating("x", 10)"#) {
            $0.seedFloating()
        }
        let applier = glide.fixture.core.tiler.applier
        var owed: [() -> Void] = []
        applier.scheduleResend = { _, work in owed.append(work) }
        let first = CGRect(x: 10, y: 10, width: 300, height: 200)
        let last = first.offsetBy(dx: 40, dy: 0)
        for frame in [first, last] {
            applier.applyInstant(
                WindowID(1),
                frame,
                setSize: true,
                resend: true,
                latestWins: true
            )
        }
        await drain()
        #expect(glide.log.written == [last])
        for work in owed { work() }
        await drain()
        #expect(glide.log.written == [last, last])
    }

    /// A resend due while its merged set still waits would retire
    /// the set and land the pair as one write (#2187), so it waits.
    @Test("A resend waits for the merged set it follows")
    func resendWaitsForWaitingSet() async throws {
        let glide = try await glide(#"KiwiDesk.move_floating("x", 10)"#) {
            $0.seedFloating()
        }
        let applier = glide.fixture.core.tiler.applier
        var owed: [() -> Void] = []
        applier.scheduleResend = { _, work in owed.append(work) }
        let first = CGRect(x: 10, y: 10, width: 300, height: 200)
        let last = first.offsetBy(dx: 40, dy: 0)
        for frame in [first, last] {
            applier.applyInstant(
                WindowID(1),
                frame,
                setSize: true,
                resend: true,
                latestWins: true
            )
        }
        let due = owed
        owed = []
        for work in due { work() }
        await drain()
        #expect(glide.log.written == [last])
        for work in owed { work() }
        await drain()
        #expect(glide.log.written == [last, last])
    }
}

import ApplicationServices
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The applier counts a window's frame blocks from dispatch to
/// return (#4139), so the settle probe never reads past our own
/// unsent writes. The element is the test process's own, so every
/// block rides the main queue, which stays put until `drain`.
@Suite("Frame blocks in flight (#4139)", .serialized)
@MainActor
struct FramesInFlightTests {
    private let w = WindowID(1)
    private let frame = CGRect(x: 0, y: 0, width: 300, height: 200)

    private func makeApplier() -> FrameApplier {
        let applier = FrameApplier()
        let element = AXUIElementCreateApplication(getpid())
        applier.elementProvider = { _ in element }
        applier.ownWindowMove = { _, _, _ in false }
        applier.writer = FrameWriter(
            setFrame: { _, _ in },
            setPosition: { _, _ in },
            writeEUI: { _, _ in },
            setSize: { _, _ in }
        )
        return applier
    }

    private func drain() async {
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
    }

    @Test("A spring frame is in flight until its block returns")
    func springFrameReturns() async {
        let applier = makeApplier()
        #expect(!applier.inFlight.isBusy(w))
        applier.apply(w, frame, setSize: true)
        applier.apply(w, frame.offsetBy(dx: 10, dy: 0), setSize: true)
        #expect(applier.inFlight.isBusy(w))
        await drain()
        #expect(!applier.inFlight.isBusy(w))
    }

    @Test("Merged instant frames are in flight until their block returns")
    func mergedInstantsReturn() async {
        let applier = makeApplier()
        for dx in stride(from: 0, to: 40, by: 10) {
            applier.applyInstant(
                w,
                frame.offsetBy(dx: CGFloat(dx), dy: 0),
                setSize: true,
                latestWins: true
            )
        }
        #expect(applier.inFlight.isBusy(w))
        await drain()
        #expect(!applier.inFlight.isBusy(w))
    }

    /// A newer ask retires the waiting merged set, whose block then
    /// writes nothing: it still returns its count.
    @Test("A block whose frame was retired still returns its count")
    func retiredBlockReturns() async {
        let applier = makeApplier()
        applier.applyInstant(w, frame, setSize: true, latestWins: true)
        applier.applyInstant(w, frame.offsetBy(dx: 10, dy: 0), setSize: true)
        #expect(applier.inFlight.isBusy(w))
        await drain()
        #expect(!applier.inFlight.isBusy(w))
    }
}

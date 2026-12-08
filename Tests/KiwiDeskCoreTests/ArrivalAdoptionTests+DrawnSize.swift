import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// **A layer-0 window announced at no drawable size waits until it
/// draws** (#3828). AX announced Telegram's right-click menu before
/// the public list held it, SkyLight reading level 0, 0x0; 750 ms
/// later it sat at the screen-saver level (device, 2026-12-08).
/// Adopted in that moment it tiled, and its open and close moved a
/// split. Ordinary windows announce that way about a third of the
/// time and draw in tens of ms, so the wait ends on the draw; one
/// still undrawn at the cap is adopted as before (BetterDisplay's
/// 1x1 helper, #2840).
extension ArrivalAdoptionTests {
    private typealias Snapshot = FloatDetection.WindowServerSnapshot

    /// What the waiting arrival reads, moved between polls.
    private final class Server: @unchecked Sendable {
        var bounds: CGRect? = .zero
        var now = ContinuousClock.now
        var arms = 0
    }

    private static let normal = Snapshot(
        layer: 0,
        alpha: 1,
        bounds: CGRect(x: 100, y: 100, width: 800, height: 600)
    )
    private static let unlisted = Snapshot(
        layer: nil,
        alpha: nil,
        bounds: nil
    )

    /// The first arrival is announced unlisted at SkyLight's 0x0,
    /// the second listed at its real size; every arrival on layer 0.
    private func drawLoop() -> (EventLoop, Box, Listing, Server) {
        let (loop, box, _, listing) = makeLoop()
        for id in arrivals { listing.layers[id] = 0 }
        let waiting = arrivals[0]
        let server = Server()
        loop.readServer = { $0 == waiting ? Self.unlisted : Self.normal }
        loop.drawWait.readBounds = {
            $0 == waiting ? server.bounds : Self.normal.bounds
        }
        loop.monotonicNow = { server.now }
        loop.drawWait.onArm = { server.arms += 1 }
        return (loop, box, listing, server)
    }

    @Test("an arrival announced at 0x0 waits; a drawn one does not")
    func undrawnArrivalWaits() {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(box.created.map(\.id) == [arrivals[1]])
        #expect(box.created.allSatisfy { !$0.isFloating })
        #expect(loop.drawWait.pending[arrivals[0]] != nil)
        #expect(server.arms == 1)
    }

    @Test("a pass during the wait keeps it waiting")
    func passDuringTheWaitKeepsWaiting() {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!box.created.map(\.id).contains(arrivals[0]))
        #expect(server.arms == 1)
    }

    /// Two identical reads: one poll never hands over a window
    /// mid-change.
    @Test("drawn on two identical reads, it is adopted at once")
    func drawnArrivalIsAdopted() {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        server.bounds = CGRect(x: 0, y: 0, width: 400, height: 300)
        #expect(loop.pollDrawWaits())
        #expect(!box.created.map(\.id).contains(arrivals[0]))
        #expect(!loop.pollDrawWaits())
        #expect(box.created.map(\.id).contains(arrivals[0]))
    }

    /// The menu has risen by its settle: refused at adoption
    /// (#2069), never tracked.
    @Test("risen to the screen-saver level, it is never adopted")
    func risenArrivalIsRefused() {
        let (loop, box, listing, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        listing.layers[arrivals[0]] = FloatDetection.screenSaverLayer
        server.bounds = CGRect(x: 0, y: 0, width: 1728, height: 1117)
        _ = loop.pollDrawWaits()
        #expect(!loop.pollDrawWaits())
        #expect(!box.created.map(\.id).contains(arrivals[0]))
        #expect(loop.elements[pid]?[arrivals[0]] == nil)
    }

    /// BetterDisplay keeps a 1x1, alpha-0 window: past the cap it
    /// is adopted as before.
    @Test("still undrawn at the cap, it is adopted")
    func undrawnAtTheCapIsAdopted() {
        let (loop, box, _, server) = drawLoop()
        server.bounds = CGRect(x: 9, y: 41, width: 1, height: 1)
        loop.reconcileOffMain(pid: pid, app: ref)
        _ = loop.pollDrawWaits()
        #expect(loop.pollDrawWaits())
        #expect(!box.created.map(\.id).contains(arrivals[0]))
        server.now += loop.drawWait.cap
        #expect(!loop.pollDrawWaits())
        #expect(box.created.map(\.id).contains(arrivals[0]))
    }

    @Test("the app's detach forgets its waiting windows")
    func detachForgetsTheWait() {
        let (loop, _, _, _) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!loop.drawWait.pending.isEmpty)
        loop.detach(pid: pid, restoreEnhancedUI: false)
        #expect(loop.drawWait.pending.isEmpty)
    }
}

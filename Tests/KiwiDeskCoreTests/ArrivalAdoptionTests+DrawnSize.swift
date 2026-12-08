import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// **A layer-0 window announced at no drawable size waits until it
/// draws** (#3828). AX announced Telegram's right-click menu before
/// the public list held it, SkyLight reading level 0, 0x0, and it
/// rose to the screen-saver level tens of ms later (device,
/// 2026-12-08); adopted in that moment it tiled. One still undrawn
/// at the cap is adopted as before (BetterDisplay's 1x1 helper,
/// #2840).
extension ArrivalAdoptionTests {
    private typealias Snapshot = FloatDetection.WindowServerSnapshot

    /// What the waiting arrival reads, moved between polls.
    private final class Server: @unchecked Sendable {
        /// SkyLight's bounds.
        var bounds: CGRect? = .zero
        /// The public list's entry.
        var listed = Snapshot(layer: nil, alpha: nil, bounds: nil)
        /// Entries the next reads return first, one per read.
        var nextListed: [Snapshot] = []

        func readListed() -> Snapshot {
            nextListed.isEmpty ? listed : nextListed.removeFirst()
        }
        var now = ContinuousClock.now
        var arms = 0
    }

    private static let drawn = CGRect(x: 100, y: 100, width: 800, height: 600)
    private static let helper = CGRect(x: 9, y: 41, width: 1, height: 1)
    private static let normal = Snapshot(layer: 0, alpha: 1, bounds: drawn)

    /// The first arrival is announced unlisted at SkyLight's 0x0,
    /// the second listed at its real size; every arrival on layer 0.
    private func drawLoop() -> (EventLoop, Box, Listing, Server) {
        let (loop, box, _, listing) = makeLoop()
        for id in arrivals { listing.layers[id] = 0 }
        let waiting = arrivals[0]
        let server = Server()
        loop.readServer = {
            $0 == waiting ? server.readListed() : Self.normal
        }
        loop.drawWait.readBounds = {
            $0 == waiting ? server.bounds : Self.drawn
        }
        loop.monotonicNow = { server.now }
        loop.drawWait.onArm = { server.arms += 1 }
        return (loop, box, listing, server)
    }

    private func adopted(_ box: Box) -> Bool {
        box.created.map(\.id).contains(arrivals[0])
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

    @Test("a pass during the wait keeps its deadline")
    func passDuringTheWaitKeepsWaiting() throws {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        let first = try #require(loop.drawWait.pending[arrivals[0]])
        server.now += .milliseconds(100)
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!adopted(box))
        #expect(server.arms == 1)
        let deadline = loop.drawWait.pending[arrivals[0]]?.deadline
        #expect(deadline == first.deadline)
    }

    /// The poll reads it drawn on SkyLight while the list lacks
    /// it; by `track` the list holds it at a stale 0x0. It waits
    /// on, on its first deadline.
    @Test("a handover never restarts the cap")
    func handoverKeepsTheDeadline() throws {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        let first = try #require(loop.drawWait.pending[arrivals[0]])
        server.now += .milliseconds(100)
        server.bounds = Self.drawn
        server.listed = Snapshot(layer: 0, alpha: 1, bounds: .zero)
        server.nextListed = [
            Snapshot(layer: nil, alpha: nil, bounds: nil)
        ]
        #expect(loop.pollDrawWaits())
        #expect(!adopted(box))
        let again = try #require(loop.drawWait.pending[arrivals[0]])
        #expect(again.polling)
        #expect(again.deadline == first.deadline)
        #expect(server.arms == 2)
        server.now = first.deadline
        #expect(!loop.pollDrawWaits())
        #expect(adopted(box))
    }

    /// Spent and never cleared by a `track`, the entry goes stale a
    /// cap later, so a reused id waits afresh.
    @Test("a stale spent entry lets a reused id wait again")
    func staleEntryWaitsAgain() throws {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        let first = try #require(loop.drawWait.pending[arrivals[0]])
        loop.drawWait.pending[arrivals[0]]?.polling = false
        server.now = first.deadline + loop.drawWait.cap
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!adopted(box))
        let again = try #require(loop.drawWait.pending[arrivals[0]])
        #expect(again.deadline == server.now + loop.drawWait.cap)
    }

    @Test("drawn by the next poll, it is adopted then")
    func drawnArrivalIsAdopted() {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(loop.pollDrawWaits())
        #expect(!adopted(box))
        server.bounds = CGRect(x: 0, y: 0, width: 400, height: 300)
        #expect(!loop.pollDrawWaits())
        #expect(adopted(box))
        #expect(loop.drawWait.pending.isEmpty)
    }

    /// The level alone hands it over, bounds still 0x0; listed at
    /// the screen-saver level it is refused at adoption (#2069).
    @Test("risen to the screen-saver level, it is never adopted")
    func risenArrivalIsRefused() {
        let (loop, box, listing, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        let saver = FloatDetection.screenSaverLayer
        listing.layers[arrivals[0]] = saver
        server.listed = Snapshot(layer: saver, alpha: 1, bounds: .zero)
        #expect(!loop.pollDrawWaits())
        #expect(!adopted(box))
        #expect(loop.elements[pid]?[arrivals[0]] == nil)
        #expect(loop.drawWait.pending[arrivals[0]]?.polling == false)
    }

    /// `track` meets a waiting window drawn or risen but turns it
    /// away later: its entry leaves the wait all the same.
    @Test("a drawn or risen window leaves the wait at track")
    func trackClearsASettledWait() {
        let (loop, _, _, _) = drawLoop()
        let id = arrivals[0]
        let risen = Snapshot(
            layer: FloatDetection.screenSaverLayer,
            alpha: 1,
            bounds: .zero
        )
        for (layer, read) in [
            (0, Self.normal), (FloatDetection.screenSaverLayer, risen),
        ] {
            loop.reconcileOffMain(pid: pid, app: ref)
            #expect(loop.drawWait.pending[id] != nil)
            let waits = loop.awaitsDraw(
                id,
                pid: pid,
                app: ref,
                layer: layer,
                read
            )
            #expect(!waits)
            #expect(loop.drawWait.pending[id] == nil)
        }
    }

    /// The public list still reads 0x0 while SkyLight has drawn it:
    /// both halves judge the list first, so it waits, unreconciled.
    @Test("a stale list keeps it waiting without a handover")
    func staleListKeepsWaiting() {
        let (loop, box, _, server) = drawLoop()
        server.listed = Snapshot(layer: 0, alpha: 1, bounds: .zero)
        server.bounds = Self.drawn
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(loop.pollDrawWaits())
        #expect(loop.drawWait.pending[arrivals[0]]?.polling == true)
        #expect(!adopted(box))
        server.listed = Self.normal
        #expect(!loop.pollDrawWaits())
        #expect(adopted(box))
    }

    /// SkyLight unread and the list showing a 1x1 helper: every
    /// poll reads it undrawn until the cap, never a handover loop.
    @Test("a listed helper with no level waits out its cap")
    func listedHelperWaitsItsCap() {
        let (loop, box, listing, server) = drawLoop()
        listing.layers[arrivals[0]] = nil
        server.bounds = nil
        server.listed = Snapshot(layer: 0, alpha: 0, bounds: Self.helper)
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(loop.pollDrawWaits())
        #expect(loop.pollDrawWaits())
        #expect(!adopted(box))
        server.now += loop.drawWait.cap
        #expect(!loop.pollDrawWaits())
        #expect(adopted(box))
    }

    /// BetterDisplay keeps a 1x1, alpha-0 window: past the cap it
    /// is adopted as before.
    @Test("still undrawn at the cap, it is adopted")
    func undrawnAtTheCapIsAdopted() {
        let (loop, box, _, server) = drawLoop()
        server.bounds = Self.helper
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(loop.pollDrawWaits())
        #expect(!adopted(box))
        server.now += loop.drawWait.cap
        #expect(!loop.pollDrawWaits())
        #expect(adopted(box))
        #expect(loop.drawWait.pending.isEmpty)
    }

    /// Without its poll the next pass past the cap adopts it.
    @Test("a pass past the cap adopts it with no poll")
    func passPastTheCapAdopts() {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        server.now += loop.drawWait.cap
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(adopted(box))
    }

    /// Its app is reconciled once to judge it; here AX still lists
    /// it, so a transient nil read costs no adoption.
    @Test("a window neither list holds is forgotten and re-judged")
    func goneWindowIsForgotten() {
        let (loop, box, _, server) = drawLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        server.bounds = nil
        #expect(!loop.pollDrawWaits())
        #expect(loop.drawWait.pending.isEmpty)
        #expect(adopted(box))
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

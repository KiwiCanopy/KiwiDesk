import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// **A window listed on the normal layer at no drawable size waits
/// once for its re-track** (#3828). Telegram's right-click menu
/// lists at layer 0, 0x0, for ~70 ms, then rises to the
/// screen-saver level (device, 2026-12-08); adopted in that moment
/// it tiled, and its open and close moved a split. A window still
/// drawn at no size on the re-track's pass is adopted as before
/// (BetterDisplay's 1x1 helper, #2840).
extension ArrivalAdoptionTests {
    private typealias Snapshot = FloatDetection.WindowServerSnapshot

    private static let menuOrderIn = Snapshot(
        layer: 0,
        alpha: 1,
        bounds: .zero
    )
    private static let helper = Snapshot(
        layer: 0,
        alpha: 0,
        bounds: CGRect(x: 9, y: 41, width: 1, height: 1)
    )
    private static let normal = Snapshot(
        layer: 0,
        alpha: 1,
        bounds: CGRect(x: 100, y: 100, width: 800, height: 600)
    )

    /// A loop whose first arrival lists as `first` and the second
    /// as a normal window, every arrival on layer 0.
    private func degenerateLoop(
        first: Snapshot = menuOrderIn
    ) -> (EventLoop, Box, Listing, ServerReading) {
        let (loop, box, _, listing) = makeLoop()
        for id in arrivals { listing.layers[id] = 0 }
        let degenerate = arrivals[0]
        let server = ServerReading(first)
        loop.readServer = {
            $0 == degenerate ? server.value : Self.normal
        }
        return (loop, box, listing, server)
    }

    @Test("a layer-0 arrival listed at 0x0 waits for its re-track")
    func degenerateArrivalWaits() {
        let (loop, box, _, _) = degenerateLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(box.created.map(\.id) == [arrivals[1]])
        #expect(box.created.allSatisfy { !$0.isFloating })
        #expect(loop.elements[pid]?[arrivals[0]] == nil)
        #expect(loop.transientRetried[pid]?.contains(arrivals[0]) == true)
        #expect(loop.pendingRetrack.contains(pid))
    }

    @Test("a pass before the re-track fires drops it again")
    func passBeforeTheRetrackDropsAgain() {
        let (loop, box, _, _) = degenerateLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!box.created.map(\.id).contains(arrivals[0]))
    }

    /// The menu has risen by its re-track: ignored at adoption
    /// (#2069), never tracked.
    @Test("the re-track finds it at the screen-saver level")
    func retrackAtScreenSaverIgnores() {
        let (loop, box, listing, server) = degenerateLoop()
        loop.reconcileOffMain(pid: pid, app: ref)
        _ = loop.drainPendingRetrack()
        let raised = FloatDetection.screenSaverLayer
        listing.layers[arrivals[0]] = raised
        server.value = Snapshot(
            layer: raised,
            alpha: 1,
            bounds: CGRect(x: 0, y: 0, width: 1728, height: 1117)
        )
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!box.created.map(\.id).contains(arrivals[0]))
        #expect(loop.elements[pid]?[arrivals[0]] == nil)
    }

    /// BetterDisplay's helper keeps its 1x1, alpha-0 window: the
    /// re-track's pass adopts it as before, 750 ms late.
    @Test("still undrawn on the re-track's pass, it is adopted")
    func stillUndrawnAtTheRetrackIsAdopted() {
        let (loop, box, _, _) = degenerateLoop(first: Self.helper)
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!box.created.map(\.id).contains(arrivals[0]))
        _ = loop.drainPendingRetrack()
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(box.created.map(\.id).contains(arrivals[0]))
        #expect(loop.transientRetried[pid]?.contains(arrivals[0]) == false)
    }

    /// Telegram mints a new id per menu: a ledger kept until the
    /// app detaches would fill its cap, and the next menu would
    /// get no retry and tile again.
    @Test("a full ledger of unlisted ids still lets an arrival wait")
    func prunedLedgerStillRetries() {
        let (loop, box, _, _) = degenerateLoop()
        loop.transientRetried[pid] = Set(
            (0..<EventLoop.transientRetryCap).map {
                WindowID(91_000_000 + UInt32($0))
            }
        )
        loop.reconcileOffMain(pid: pid, app: ref)
        #expect(!box.created.map(\.id).contains(arrivals[0]))
        #expect(loop.transientRetried[pid] == [arrivals[0]])
    }
}

/// The degenerate arrival's snapshot, moved between passes.
private final class ServerReading: @unchecked Sendable {
    var value: FloatDetection.WindowServerSnapshot
    init(_ value: FloatDetection.WindowServerSnapshot) {
        self.value = value
    }
}

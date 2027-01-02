import AppKit
import Testing

@testable import KiwiDeskCore

/// A drag marker is ordered when it changes and when the WindowServer
/// reports that the dragged window was restacked, and on every event
/// where no such report comes.
@Suite("Drag marker orders")
@MainActor
struct DragMarkerOrderTests {
    private let window = WindowID(7)
    private let slot = CGRect(x: 10, y: 20, width: 300, height: 200)
    private let other = CGRect(x: 400, y: 20, width: 300, height: 200)
    private let look = TilingSettings().dragMarkerLook

    @MainActor
    private final class Box {
        var orders: [CGWindowID] = []
        var watched: [WindowID?] = []
    }

    private func makeOverlay(
        reported: Bool
    ) -> (overlay: DragOverlay, box: Box) {
        let overlay = DragOverlay()
        let box = Box()
        overlay.order = { _, window in box.orders.append(window) }
        overlay.watch = {
            box.watched.append($0)
            return reported && $0 != nil
        }
        return (overlay, box)
    }

    private func show(_ overlay: DragOverlay, at frame: CGRect) {
        overlay.showDropZone(at: frame, look: look, beneath: window.raw)
    }

    @Test("an unchanged marker is ordered once")
    func unchangedIsOrderedOnce() {
        let (overlay, box) = makeOverlay(reported: true)
        defer { overlay.hideAll() }
        for _ in 0..<5 { show(overlay, at: slot) }
        #expect(box.orders == [window.raw])
        show(overlay, at: other)
        #expect(box.orders.count == 2)
        #expect(overlay.dropZoneFrame == other)
    }

    @Test("without a report every event orders, as before")
    func unreportedOrdersEveryEvent() {
        let (overlay, box) = makeOverlay(reported: false)
        defer { overlay.hideAll() }
        for _ in 0..<5 { show(overlay, at: slot) }
        #expect(box.orders.count == 5)
    }

    @Test("a restacked window takes both markers with it")
    func restackOrdersBoth() {
        let (overlay, box) = makeOverlay(reported: true)
        defer { overlay.hideAll() }
        overlay.showGhost(at: other, look: look, beneath: window.raw)
        show(overlay, at: slot)
        box.orders = []
        overlay.restack(beneath: window)
        #expect(box.orders.count == 2)
        // Another window's restack is no business of theirs.
        overlay.restack(beneath: WindowID(8))
        #expect(box.orders.count == 2)
    }

    @Test("a hidden marker is ordered again when it comes back")
    func hiddenMarkerReturns() {
        let (overlay, box) = makeOverlay(reported: true)
        defer { overlay.hideAll() }
        show(overlay, at: slot)
        overlay.hideDropZone()
        box.orders = []
        overlay.restack(beneath: window)
        #expect(box.orders.isEmpty)
        show(overlay, at: slot)
        #expect(box.orders == [window.raw])
    }

    /// What a marker draws beside its slot and look: the panel's
    /// appearance, read live.
    @Test("light turning dark draws the marker again")
    func appearanceRedraws() throws {
        let (overlay, box) = makeOverlay(reported: true)
        defer { overlay.hideAll() }
        show(overlay, at: slot)
        let panel = try #require(overlay.dropZone?.panel)
        panel.appearance = NSAppearance(named: .aqua)
        show(overlay, at: slot)
        box.orders = []
        show(overlay, at: slot)
        #expect(box.orders.isEmpty)
        panel.appearance = NSAppearance(named: .darkAqua)
        show(overlay, at: slot)
        #expect(box.orders == [window.raw])
    }

    /// The material wears the Fill at its own alpha, and at full alpha
    /// under Reduce transparency: no glass in either.
    @Test("Reduce transparency draws the ghost again without glass")
    func reduceTransparencyRedraws() throws {
        let (overlay, _) = makeOverlay(reported: true)
        defer { overlay.hideAll() }
        var shelf = KiwiShelf()
        shelf.tintHubAndPlates = true
        shelf.fillColor = "#14201C80"
        let tinted = DragMarkerLook(
            cornerRadius: 8,
            focusColor: look.focusColor,
            shelf: shelf,
            storedGlass: false
        )
        func alpha(reduce: Bool) throws -> CGFloat {
            LiquidGlassGate.pinning(reduce: reduce) {
                overlay.showGhost(
                    at: slot,
                    look: tinted,
                    beneath: window.raw
                )
            }
            let frost = overlay.ghost?.plate?.ground.frost
            return try #require(frost).alpha
        }
        #expect(try alpha(reduce: false) < 1)
        #expect(try alpha(reduce: true) == 1)
    }

    /// A ring or a dim plate goes directly beneath the window in
    /// hand, over the markers, and no reorder event says so.
    @Test("a ring pass puts the shown markers back on top")
    func ringPassLiftsTheMarkers() {
        let core = makeTestCore()
        core.windowServer.override = { _ in true }
        var orders = 0
        core.dragOverlay.order = { _, _ in orders += 1 }
        core.updateBorders(reassertOrder: true)
        #expect(orders == 0)
        show(core.dragOverlay, at: slot)
        defer { core.dragOverlay.hideAll() }
        #expect(orders == 1)
        core.updateBorders(reassertOrder: true)
        #expect(orders == 2)
        core.dragOverlay.hideDropZone()
        core.updateVision()
        #expect(orders == 2)
    }

    @Test("the watch ends with the drag")
    func watchEnds() {
        let (overlay, box) = makeOverlay(reported: true)
        show(overlay, at: slot)
        overlay.hideAll()
        overlay.hideAll()
        #expect(box.watched == [window, nil])
    }

    /// The core's own wiring, with no border to ask for the stream.
    @Test("the dragged window is watched, and its restack arrives")
    func coreWatchesTheDraggedWindow() {
        let core = makeTestCore()
        var requests: [Set<WindowID>] = []
        core.windowServer.override = {
            requests.append($0)
            return true
        }
        var orders = 0
        core.dragOverlay.order = { _, _ in orders += 1 }
        for _ in 0..<3 { show(core.dragOverlay, at: slot) }
        #expect(requests == [[window]])
        #expect(orders == 1)
        core.windowServer.restack(window)
        #expect(orders == 2)
        core.dragOverlay.hideAll()
        #expect(requests == [[window], []])
    }
}

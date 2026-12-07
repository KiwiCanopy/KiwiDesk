import AppKit
import CoreGraphics

/// Manages the overflow marks (#2235): one overlay per run end
/// that hides windows, following its anchor window through the
/// same `FollowSource` decisions as the sticky mark.
@MainActor
public final class OverflowMarkManager {
    /// One mark as the core wants it drawn.
    struct Spec {
        let mark: OverflowMark
        /// The anchor's steady-state frame (AX).
        let frame: CGRect
        /// VoiceOver's name for it.
        let name: String
        /// The shelf look, gated for Reduce transparency.
        let shelf: KiwiShelf
        /// Joins every Desktop: the anchor is carried (#2149).
        let spans: Bool
        /// The anchor is plated (#3814): the frame is its plate's
        /// cell.
        var plated = false
        /// The plate panel's window number, nil while it has none.
        var plateNumber: Int? = nil
    }

    private(set) var overlays: [OverflowMark.Key: OverflowMarkOverlay] =
        [:]

    /// The hover peek the marks feed (#1946), the bars' one.
    var peek: BarPeek?
    /// The areas the last bar pass stood the marks down in — the
    /// shelf's stand-down, or a Maximize there; a mark wears the
    /// shelf's look and stands down with it (#2235, #3517).
    var standingDown: Set<PlacementID> = []
    /// VoiceOver's press: the window menu of a mark's windows.
    var openMenu: @MainActor (OverflowMark, NSView) -> Void = { _, _ in }

    /// Whether the WindowServer stream delivers the window's events
    /// (`WindowServerWatch.hears`, #2275).
    var isWindowServerTracked: @MainActor (WindowID) -> Bool = { _ in
        false
    }
    /// Whether our own animation drives the window (#594).
    var isAnimating: @MainActor (WindowID) -> Bool = { _ in false }
    /// The engine's pending target frame (#881).
    var commandedFrame: @MainActor (WindowID) -> CGRect? = { _ in nil }
    /// The anchor's own size while its ask is KiwiDesk's (#3809).
    var followedSize: @MainActor (WindowID) -> CGSize? = { _ in nil }

    /// A mark panel's move, wired to `BorderManager.movePanel` in
    /// `KiwiCore+Bootstrap` (#2531); unwired it takes AppKit.
    var movePanel: PanelPlacement.Move = { _, _ in false }
    #if DEBUG
        /// Whether a mark orders its panel in; off in both
        /// `makeTestCore` twins (#1894's shape, as the shelf's).
        var ordersPanels = true
    #endif

    public init() {}

    /// Windows carrying a mark.
    var anchors: Set<WindowID> { Set(overlays.values.map(\.mark.anchor)) }

    /// Synchronizes the drawn marks to `desired`.
    func sync(_ desired: [Spec], reassertOrder: Bool = false) {
        let wanted = Set(desired.map(\.mark.key))
        for (key, overlay) in overlays where !wanted.contains(key) {
            // Hidden first, so its list fades rather than shrinking
            // into a mark that is gone (#2563).
            overlay.hide()
            if peek?.shown?.view === overlay.view { peek?.dismiss() }
            overlays[key] = nil
        }
        for spec in desired {
            let overlay = overlays[spec.mark.key] ?? made(spec.mark)
            overlays[spec.mark.key] = overlay
            // A re-anchored mark lists other windows from another
            // place, so a peek open on it would read stale; it
            // shrinks into the mark as now drawn.
            let stale = overlay.mark != spec.mark
            overlay.set(spec.mark, name: spec.name, shelf: spec.shelf)
            overlay.setSpans(spec.spans)
            overlay.setPlate(spec.plated, number: spec.plateNumber)
            // A plate stands still in its cell; its parked window's
            // frames never reach the mark (#3814).
            place(
                overlay,
                frame: overlay.plated
                    ? spec.frame
                    : FollowSource.syncFrame(
                        spec: spec.frame,
                        held: overlay.lastFrame,
                        animating: isAnimating(spec.mark.anchor),
                        commanded: commandedFrame(spec.mark.anchor),
                        observed: followedSize(spec.mark.anchor)
                    )
            )
            if stale, peek?.shown?.view === overlay.view {
                peek?.dismiss()
            }
            if BorderManager.ordersOverlay(
                reassert: reassertOrder,
                needsOrder: overlay.needsOrder,
                tracked: isWindowServerTracked(spec.mark.anchor)
            ) {
                overlay.order()
            }
        }
    }

    /// Follows a moving or animating anchor
    /// (`FollowSource.renderFrame`, #285, #594, #677).
    func follow(
        _ id: WindowID,
        windowFrame: CGRect,
        source: FollowSource,
        pin: SizePin?
    ) {
        guard
            let frame = source.renderFrame(
                reported: windowFrame,
                pin: pin,
                observed: followedSize(id),
                wsTracked: isWindowServerTracked(id),
                animating: isAnimating(id)
            )
        else { return }
        each(id, plated: false) { place($0, frame: frame) }
    }

    /// Repositions from WindowServer bounds (the watch's frame
    /// phase).
    func reposition(_ id: WindowID, windowFrame: CGRect) {
        each(id, plated: false) { place($0, frame: windowFrame) }
    }

    /// Places `overlay` on its anchor framed `frame`; a mark that
    /// moved on screen closes the list open on it (#2563), which
    /// would otherwise stand over a window no longer there. It reads
    /// the mark's placed frame, since its channels hand frames that
    /// differ while the mark stays put.
    private func place(_ overlay: OverflowMarkOverlay, frame: CGRect) {
        let was = overlay.placedFrame
        overlay.update(frame: frame)
        if let was, was != overlay.placedFrame,
            peek?.shown?.view === overlay.view
        {
            peek?.dismiss()
        }
    }

    /// Re-stacks above the anchor (the watch's restack phase).
    func reassert(_ id: WindowID) {
        each(id) { $0.order() }
    }

    /// Owes `id`'s marks a stack at the next sync: carried.
    func oweOrder(_ id: WindowID) {
        each(id) { $0.oweOrder() }
    }

    /// The shelf a mark panel wears — the peek wears it too.
    func shelf(drawnIn window: NSWindow) -> KiwiShelf? {
        overlays.values.first { $0.panel === window }?.view.shelfLook
    }

    /// Removes and hides every mark.
    func clear() {
        for overlay in overlays.values {
            // Hidden first, as in `sync`, so the list fades.
            overlay.hide()
            if peek?.shown?.view === overlay.view { peek?.dismiss() }
        }
        overlays = [:]
    }

    /// `plated: false` skips a mark on a plate, which no frame of
    /// its parked window moves.
    private func each(
        _ id: WindowID,
        plated: Bool? = nil,
        _ body: (OverflowMarkOverlay) -> Void
    ) {
        for overlay in overlays.values
        where overlay.mark.anchor == id
            && (plated == nil || overlay.plated == plated)
        {
            body(overlay)
        }
    }

    private func made(_ mark: OverflowMark) -> OverflowMarkOverlay {
        let overlay = OverflowMarkOverlay(mark: mark, movePanel: movePanel)
        #if DEBUG
            overlay.ordersPanel = ordersPanels
        #endif
        let view = overlay.view
        view.onClick = { [weak self, weak overlay] in
            guard let overlay else { return }
            self?.peek?.show(
                overlay.view,
                source: .run(overlay.mark.windows),
                space: overlay.mark.space,
                edge: overlay.mark.end.peekEdge
            )
        }
        view.onPress = { [weak self, weak overlay] in
            guard let self, let overlay else { return }
            self.openMenu(overlay.mark, overlay.view)
        }
        overlay.onPanelPress = { [weak self] hit, type in
            self?.peek?.pressed(on: hit, type: type)
        }
        return overlay
    }
}

extension OverflowMark.End {
    /// The edge the peek opens away from: into the run.
    var peekEdge: AppBarEdge {
        switch self {
        case .top: .top
        case .bottom: .bottom
        case .left: .left
        case .right: .right
        }
    }
}

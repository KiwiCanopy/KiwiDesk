import AppKit
import CoreGraphics

/// Manages the on-window state marks (#414): sticky and, since
/// #1799, floating — one plate per window, sticky outermost
/// (`BorderManager`).
@MainActor
public final class StickyMarkManager {
    /// One glyph on a window's plate.
    public struct Glyph: Equatable {
        public enum Kind: Equatable {
            case sticky
            case floating
            /// The pocket window's, alone on its plate (#2446).
            case pocket
        }

        public let kind: Kind
        /// Symbol name (`StickyStyle.symbolName(for:)`, #445,
        /// #3284; `FloatingStyle.symbolName`), drawn through
        /// `SymbolImage`.
        public let symbolName: String
        /// Hex color string; empty = automatic (#429).
        public let color: String

        public static func sticky(
            _ symbolName: String = StickyStyle.symbolName,
            color: String = ""
        ) -> Glyph {
            Glyph(kind: .sticky, symbolName: symbolName, color: color)
        }

        /// The pocket mark, drawn by `PocketMark` rather than a
        /// symbol (#2446), its pocket in `color` (#2671).
        public static func pocket(color: String = "") -> Glyph {
            Glyph(kind: .pocket, symbolName: "", color: color)
        }

        /// The tint a template symbol takes; the pocket's colour is
        /// drawn into its own image, so it takes none (#2671, #2831).
        var symbolHex: String { kind == .pocket ? "" : color }

        public static func floating(color: String = "") -> Glyph {
            Glyph(
                kind: .floating,
                symbolName: FloatingStyle.symbolName,
                color: color
            )
        }
    }

    /// Window mark specification.
    public struct Spec: Equatable {
        public let window: WindowID
        public let frame: CGRect
        /// Outermost first: sticky, then floating (#1799) — the
        /// init orders them, so no caller can hand them reversed.
        public let glyphs: [Glyph]
        /// Liquid Glass as drawn — the stored leaf through
        /// `LiquidGlassGate` (#1621).
        public let glass: Bool
        /// Whether the window is carried across Desktops
        /// (`stickyReachCarried`), its mark then on every one.
        public let spans: Bool

        public init(
            window: WindowID,
            frame: CGRect,
            glyphs: [Glyph] = [.sticky()],
            glass: Bool,
            spans: Bool = false
        ) {
            self.window = window
            self.frame = frame
            self.glyphs = glyphs.sorted {
                $0.kind == .sticky && $1.kind != .sticky
            }
            self.glass = glass
            self.spans = spans
        }
    }

    private(set) var overlays: [WindowID: StickyMarkOverlay] =
        [:]

    /// Whether the WindowServer stream delivers the window's
    /// events to the mark (`WindowServerWatch.hears`, #2275).
    public var isWindowServerTracked: @MainActor (WindowID) -> Bool = { _ in
        false
    }

    /// Whether active animation drives window
    /// (`AnimationEngine.isAnimating`, #594).
    public var isAnimating: @MainActor (WindowID) -> Bool = { _ in
        false
    }

    /// Engine's pending target frame (`KiwiCore+Bootstrap`, #881).
    public var commandedFrame: @MainActor (WindowID) -> CGRect? = {
        _ in nil
    }
    /// The window's own size while its ask is KiwiDesk's (#3809).
    var followedSize: @MainActor (WindowID) -> CGSize? = { _ in nil }

    /// A mark panel's move, wired to `BorderManager.movePanel` in
    /// `KiwiCore+Bootstrap` (#2531); unwired it takes AppKit.
    var movePanel: PanelPlacement.Move = { _, _ in false }

    /// The cell plate standing in for the window (#3814): the mark
    /// rides it, stacked above its panel.
    var standIn: @MainActor (WindowID) -> OverlayStandIn? = { _ in nil }

    public init() {}

    /// Windows currently displaying a mark.
    public var markedWindows: Set<WindowID> {
        Set(overlays.keys)
    }

    /// Frame used in the last positioning update.
    public func lastFrame(_ id: WindowID) -> CGRect? {
        overlays[id]?.lastFrame
    }

    /// Synchronizes visible marks to desired specs (#596).
    /// `reassertOrder` re-stacks every mark — the settle passes';
    /// a steady sync stacks only a mark that needs it, the
    /// WindowServer reorder events keeping the rest (#2026, as
    /// the ring's #1925).
    public func sync(_ desired: [Spec], reassertOrder: Bool = false) {
        let wanted = Set(desired.map(\.window))
        for (id, overlay) in overlays
        where !wanted.contains(id) {
            overlay.hide()
            overlays[id] = nil
        }
        for spec in desired {
            let overlay =
                overlays[spec.window]
                ?? StickyMarkOverlay(
                    window: spec.window.raw,
                    movePanel: movePanel
                )
            overlays[spec.window] = overlay
            overlay.setSpans(spec.spans)
            overlay.setGlass(spec.glass)
            overlay.setGlyphs(spec.glyphs)
            let plate = standIn(spec.window)
            overlay.setStackAbove(plate?.panel)
            overlay.update(
                frame: FollowSource.syncFrame(
                    spec: spec.frame,
                    held: overlay.lastFrame,
                    animating: isAnimating(spec.window),
                    commanded: commandedFrame(spec.window),
                    observed: followedSize(spec.window),
                    standIn: plate?.frame
                )
            )
            if BorderManager.ordersOverlay(
                reassert: reassertOrder,
                needsOrder: overlay.needsOrder,
                tracked: isWindowServerTracked(spec.window)
            ) {
                overlay.order()
            }
        }
    }

    /// Follows moving/animating window frame
    /// (`FollowSource.renderFrame`, #285, #594, #677).
    public func follow(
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
                standIn: standIn(id)?.frame,
                wsTracked: isWindowServerTracked(id),
                animating: isAnimating(id)
            )
        else { return }
        overlays[id]?.update(frame: frame)
    }

    /// Direct un-guarded reposition from WindowServer bounds (the
    /// watch's frame phase).
    public func reposition(_ id: WindowID, windowFrame: CGRect) {
        let frame = FollowSource.boundsFrame(
            windowFrame,
            standIn: standIn(id)?.frame
        )
        overlays[id]?.update(frame: frame)
    }

    /// Owes `id`'s mark a stack at the next sync (#2026).
    func oweOrder(_ id: WindowID) {
        overlays[id]?.oweOrder()
    }

    /// Re-orders mark above window following z-order changes
    /// (the watch's restack phase, #414).
    public func reassert(_ id: WindowID) {
        overlays[id]?.order()
    }

    /// Flashes expanded home-space reorder hint (#421).
    /// Returns whether a pill was actually DRAWN (#1255): a
    /// window with no sticky glyph silently draws nothing — the
    /// pills are sticky's (#1799) — and the refusal's sound
    /// follows the drawing.
    @discardableResult
    public func flash(
        _ id: WindowID,
        format: String,
        mark: SpaceMark,
        delay: TimeInterval
    ) -> Bool {
        guard let overlay = overlays[id], overlay.isSticky else {
            return false
        }
        overlay.flash(
            format: format,
            mark: mark,
            delay: delay
        )
        return true
    }

    /// Removes and hides all active marks.
    public func clear() {
        for overlay in overlays.values { overlay.hide() }
        overlays = [:]
    }
}

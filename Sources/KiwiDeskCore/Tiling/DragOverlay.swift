import AppKit

/// Visual drag feedback: the ghost at the dragged window's home slot
/// and the drop zone at the slot a drop would swap with (#2797,
/// #3583). Both are borderless click-through panels that never take
/// focus or join the window cycle; frames are AX coordinates, flipped
/// at the AppKit boundary. How each draws is `DragMarkerView`'s, from
/// the one `DragMarkerLook` every call hands it.
@MainActor
public final class DragOverlay {
    /// One marker's panel and the drawing it hosts.
    @MainActor
    final class Marker {
        let panel: NSPanel
        let view = DragMarkerView()
        var plate: SwitchPlateView? { view.plate }
        /// What it was last placed for, nil while hidden.
        fileprivate(set) var drawn: Drawn?

        init(panel: NSPanel) {
            self.panel = panel
            panel.contentView = view
        }

        /// AppKit keeps a visible panel alive after its owner is
        /// gone, so a dropped marker would stay on screen (#1868).
        isolated deinit {
            panel.orderOut(nil)
        }
    }

    /// Everything a marker's place and picture follow from, as the
    /// live settings resolve it: the panel's Cocoa frame, the ground
    /// past the glass gate, the ink past the accent fallback.
    struct Drawn: Equatable {
        let frame: CGRect
        let look: DragMarkerLook
        let window: CGWindowID
        let ground: SwitchPlateView.Ground
        let ink: CGColor
        let dark: Bool
    }

    private(set) var ghost: Marker?
    private(set) var dropZone: Marker?
    /// The AX frame the drop zone shows at, nil while hidden; read
    /// by tests, which see no panel geometry.
    private(set) var dropZoneFrame: CGRect?

    /// Watches the dragged window's stacking, nil ending it, and
    /// answers whether a restack will be reported through
    /// `restack(beneath:)`. Unwired it never is, so a marker orders on
    /// every event.
    var watch: @MainActor (WindowID?) -> Bool = { _ in false }
    /// One order of a marker, a WindowServer round trip.
    var order: @MainActor (NSPanel, CGWindowID) -> Void = {
        $0.order(.below, relativeTo: Int($1))
    }
    private var watching = false

    public init() {}

    public var isGhostVisible: Bool {
        ghost?.panel.isVisible ?? false
    }

    public var isDropZoneVisible: Bool {
        dropZone?.panel.isVisible ?? false
    }

    /// Marks the dragged window's home slot in AX coordinates, the
    /// panel directly beneath `window`, the window being dragged.
    public func showGhost(
        at frame: CGRect,
        look: DragMarkerLook,
        beneath window: CGWindowID
    ) {
        let marker = ghost ?? Marker(panel: makePanel())
        ghost = marker
        place(marker, as: .ghost, at: frame, look, beneath: window)
    }

    /// Marks the swap target's slot in AX coordinates, ordered like
    /// the ghost.
    public func showDropZone(
        at frame: CGRect,
        look: DragMarkerLook,
        beneath window: CGWindowID
    ) {
        let marker = dropZone ?? Marker(panel: makePanel())
        dropZone = marker
        dropZoneFrame = frame
        place(marker, as: .dropZone, at: frame, look, beneath: window)
    }

    /// Hides only a shown panel: a grab calls it per event, and
    /// each `orderOut` is a WindowServer round trip (#3266).
    public func hideGhost() {
        ghost?.drawn = nil
        if let panel = ghost?.panel, panel.isVisible { panel.orderOut(nil) }
    }

    public func hideDropZone() {
        dropZoneFrame = nil
        dropZone?.drawn = nil
        if let panel = dropZone?.panel, panel.isVisible {
            panel.orderOut(nil)
        }
    }

    public func hideAll() {
        hideGhost()
        hideDropZone()
        guard watching else { return }
        watching = false
        _ = watch(nil)
    }

    /// Puts each shown marker back beneath `window`, whose stacking
    /// changed.
    func restack(beneath window: WindowID) {
        for marker in [ghost, dropZone] {
            guard let marker, marker.drawn?.window == window.raw
            else { continue }
            order(marker.panel, window.raw)
        }
    }

    /// Puts each shown marker back beneath its window, after KiwiDesk
    /// ordered a panel of its own there, which no stream reports.
    func restackShown() {
        for case let marker? in [ghost, dropZone] {
            guard let window = marker.drawn?.window else { continue }
            order(marker.panel, window)
        }
    }

    /// Sets the frame and orders the panel in at the normal level,
    /// directly beneath the dragged window: never over a bar or the
    /// pocket, and never blurring the window in hand (#1620, #2797).
    private func place(
        _ marker: Marker,
        as kind: DragMarkerView.Kind,
        at frame: CGRect,
        _ look: DragMarkerLook,
        beneath window: CGWindowID
    ) {
        let drawn = Drawn(
            frame: GeometryUtils.flip(
                frame,
                primaryHeight: GeometryUtils.primaryHeight
            ),
            look: look,
            window: window,
            ground: SwitchPlateView.Ground(
                shelf: look.shelf,
                glass: LiquidGlassGate.rendered(glass: look.storedGlass)
            ),
            ink: DragMarkerView.focusInk(look.focusColor).cgColor,
            dark: marker.panel.effectiveAppearance.bestMatch(
                from: [.aqua, .darkAqua]
            ) == .darkAqua
        )
        let restacks = watch(WindowID(window))
        watching = true
        let same = marker.drawn == drawn
        // A window raised mid-drag would bury the marker, so an
        // unchanged one is ordered again on every event, save where
        // the WindowServer reports that raise itself.
        if same, restacks { return }
        if !same {
            marker.panel.setFrame(drawn.frame, display: true)
        }
        order(marker.panel, window)
        guard !same else { return }
        marker.view.render(kind, look: look)
        marker.drawn = drawn
    }

    /// An `ActiveGlassPanel`, so the ghost's glass wears the
    /// key-window rim (#3583) without taking the keyboard.
    private func makePanel() -> NSPanel {
        let panel = ActiveGlassPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .normal
        panel.isReleasedWhenClosed = false
        // Shown only while KiwiDesk orders it in: `hideGhost` reads
        // `isVisible`, which a deactivation hide would fool (#3266).
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [
            .transient,
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .ignoresCycle,
        ]
        return panel
    }
}

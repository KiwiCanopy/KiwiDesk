import AppKit

/// A look card's focus rings (#3777): the live ring's own layers
/// (`BorderRingLayers`) around each of the card's windows, chosen
/// by the live rule (`KiwiCore.borderSpecs`), in one view the size
/// of the screen below the menu bar. Inert to the pointer.
@MainActor
public final class LookCardRingsView: NSView {
    /// The screen below the menu bar, AX: the rect this view's
    /// bounds stand for.
    public let screen: CGRect
    private(set) var rings: [BorderRingLayers] = []

    init(screen: CGRect) {
        self.screen = screen
        super.init(frame: CGRect(origin: .zero, size: screen.size))
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    public override var isFlipped: Bool { true }

    public override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Draws one ring around `window` (AX) as `spec` asks.
    func add(_ spec: BorderManager.Spec, order: BorderGeometry.Order) {
        let geometry = BorderGeometry.compute(
            windowFrame: spec.frame,
            width: spec.width,
            cornerStyle: spec.cornerStyle,
            order: order,
            glowBlur: spec.glowBlur,
            sheen: spec.sheen
        )
        let ring = BorderRingLayers()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.container.frame = geometry.overlayFrame.offsetBy(
            dx: -screen.minX,
            dy: -screen.minY
        )
        // The view is flipped; the ring's paths are drawn y-up.
        ring.container.isGeometryFlipped = true
        ring.draw(
            geometry: geometry,
            colorHex: spec.colorHex,
            scale: window?.backingScaleFactor ?? 2
        )
        CATransaction.commit()
        layer?.addSublayer(ring.container)
        rings.append(ring)
    }
}

extension KiwiCore {
    /// The rings `desk`'s windows wear in `settings`, by the live
    /// rule and drawn by the live ring's layers (#3777). Nil where
    /// the look draws none.
    public func lookCardRings(
        on desk: LookCardDesk,
        wearing settings: TilingSettings
    ) -> LookCardRingsView? {
        let style = settings.borderStyle
        let specs = Self.borderSpecs(
            style: style,
            focused: desk.windows.first(where: \.focused)?.id,
            slots: desk.windows.map { ($0.id, $0.frame) },
            overlays: [],
            fillsDisplay: [],
            isMonocle: activeSpace?.mode == .monocle,
            focusedRingSuppressed: false,
            sheen: style.sheen
        )
        guard !specs.isEmpty else { return nil }
        let view = LookCardRingsView(screen: desk.screen)
        let order: BorderGeometry.Order =
            style.drawOrder == .front ? .above : .below
        for spec in specs { view.add(spec, order: order) }
        return view
    }
}

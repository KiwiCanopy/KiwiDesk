import AppKit

/// One drag marker's drawing (#3583): the drop zone a flat wash of
/// the focus border colour with a hairline of it; the ghost the
/// plate a Space switch slides a window as, without its icon — the
/// shelf's Fill on clear glass under "Tint KiwiHub and plates", else
/// untinted glass, else the material.
@MainActor
final class DragMarkerView: NSView {
    /// Which marker the view draws.
    enum Kind: Sendable, Equatable {
        case dropZone
        case ghost
    }

    /// The ghost's plate, made again only when its ground changes,
    /// since a drag draws per pointer move.
    private(set) var plate: SwitchPlateView?

    /// The drop zone: a flat wash and a hairline of the focus
    /// colour, no glass, so the window a drop swaps with stays sharp
    /// beneath it (owner, #3583).
    static let washAlpha: CGFloat = 0.25
    static let edgeAlpha: CGFloat = 0.8
    static let edgeWidth: CGFloat = 1

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    convenience init() { self.init(frame: .zero) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Paints `kind` in `look`, the glass leaf resolved through the
    /// gate here alone.
    func render(_ kind: Kind, look: DragMarkerLook) {
        switch kind {
        case .dropZone:
            renderDropZone(look)
        case .ghost:
            renderGhost(
                look,
                glass: LiquidGlassGate.rendered(glass: look.storedGlass)
            )
        }
    }

    /// The focus colour, the system accent where it has none; the
    /// drop zone sets its own alphas on it.
    static func focusInk(_ hex: String) -> NSColor {
        KiwiShelf.hasColour(hex)
            ? NSColor(kiwiHex: hex) : NSColor.controlAccentColor
    }

    /// Paints the drop zone: the wash on the layer, the hairline as
    /// its border.
    func renderDropZone(_ look: DragMarkerLook) {
        guard let layer else { return }
        let ink = Self.focusInk(look.focusColor)
        layer.cornerRadius = look.cornerRadius
        layer.backgroundColor =
            ink.withAlphaComponent(Self.washAlpha).cgColor
        layer.borderWidth = Self.edgeWidth
        layer.borderColor = ink.withAlphaComponent(Self.edgeAlpha).cgColor
        plate?.isHidden = true
    }

    /// Paints the ghost as a Space-switch plate without its icon, on
    /// the ground Core answers for the shelf and `drawsGlass`
    /// (already through the gate). A tinted plate's panel wears the
    /// key-window rim (#2569).
    func renderGhost(_ look: DragMarkerLook, glass drawsGlass: Bool) {
        guard let layer else { return }
        layer.borderWidth = 0
        layer.backgroundColor = NSColor.clear.cgColor
        let wanted = SwitchPlateView.Ground(
            shelf: look.shelf,
            glass: drawsGlass
        )
        (window as? ActiveGlassPanel)?.wearsActiveLook = wanted.tint != nil
        let shown = plateView(wanted)
        shown.isHidden = false
        shown.place(
            bounds,
            cornerRadius: look.cornerRadius,
            iconSide: 0,
            host: window?.effectiveAppearance ?? effectiveAppearance
        )
    }

    /// The ghost's plate on `ground`, made again when it differs.
    private func plateView(
        _ ground: SwitchPlateView.Ground
    ) -> SwitchPlateView {
        if let plate, plate.ground == ground { return plate }
        plate?.removeFromSuperview()
        let made = SwitchPlateView(ground, image: nil)
        addSubview(made)
        plate = made
        return made
    }
}

import AppKit

/// KiwiShelf's surface under one small thing of its own, a hidden
/// windows' count or a name in the Space overview: the Fill as tinted
/// glass or solid, and the shelf's rim (#2235, #4528). What stands on
/// it goes into `content`.
@MainActor
final class ShelfPlateView: NSView {
    let content = NSView()
    private let solid = NSView()
    private let tint = GlassBackdrop()
    private let rim = ShelfBorder.make()
    private var glass: NSView?

    override var isFlipped: Bool { true }

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        solid.wantsLayer = true
        solid.layer?.masksToBounds = true
        content.wantsLayer = true
        addSubview(solid)
        addSubview(content)
        addSubview(rim)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Draws the gated `shelf`'s plate, its corners at `radius`.
    func paint(_ shelf: KiwiShelf, radius: CGFloat, sheen: CGFloat = 0) {
        content.frame = bounds
        paintSurface(shelf, radius: radius)
        rim.frame = bounds
        // The shelf rims whichever surface it draws, so this one
        // takes its border whenever the border is on.
        ShelfBorder.paint(
            rim,
            shelf: shelf,
            surface: shelf.drawsPlate ? .plate : .box,
            under: nil,
            cornerRadius: radius,
            sheen: sheen
        )
    }

    private func paintSurface(_ shelf: KiwiShelf, radius: CGFloat) {
        if shelf.glassEnabled, let glass = glassView() {
            solid.isHidden = true
            glass.isHidden = false
            GlassPlate.setContent(glass, content)
            GlassPlate.update(glass, frame: bounds, cornerRadius: radius)
            GlassTint.apply(
                tint,
                in: glass,
                cornerRadius: radius,
                fill: shelf.glassFill,
                edge: .top
            )
            return
        }
        if let glass, GlassPlate.holds(glass, content) {
            GlassPlate.release(glass)
        }
        glass?.isHidden = true
        solid.isHidden = false
        solid.frame = bounds
        solid.layer?.cornerRadius = radius
        solid.layer?.backgroundColor =
            NSColor(kiwiFill: shelf.fillColor).cgColor
        if content.superview !== self {
            addSubview(content, positioned: .above, relativeTo: solid)
        }
        content.frame = bounds
    }

    /// The glass, made once beneath the content; nil below 26.
    private func glassView() -> NSView? {
        if let glass { return glass }
        guard let made = GlassPlate.make() else { return nil }
        addSubview(made, positioned: .above, relativeTo: solid)
        glass = made
        return made
    }
}

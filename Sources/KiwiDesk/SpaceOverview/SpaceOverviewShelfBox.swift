import AppKit
import KiwiDeskCore

/// One Space's bars in the overview (#4528), cut to the Space's round
/// corners. Takes no pointer: a press acts on the Space.
final class SpaceOverviewShelfBox: NSView {
    private struct Bar {
        let picture: SpaceShelfPicture
        let layer = CALayer()
        /// Round its plate where the windows are panels on the same
        /// Fill.
        let edge = CALayer()
    }

    private var bars: [Bar] = []
    private let content = SpaceOverviewLayerView()
    private var scale: CGFloat = 0

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        clipsToBounds = true
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ pictures: [SpaceShelfPicture]) {
        guard pictures != bars.map(\.picture) else { return }
        for bar in bars {
            bar.layer.removeFromSuperlayer()
            bar.edge.removeFromSuperlayer()
        }
        bars = pictures.map { Bar(picture: $0) }
        for bar in bars {
            bar.layer.contents = bar.picture.image
            // Drawn for full size, shown at half of it.
            bar.layer.minificationFilter = .trilinear
            bar.edge.borderWidth = 1
            content.layer?.addSublayer(bar.layer)
            content.layer?.addSublayer(bar.edge)
        }
    }

    /// Stands in `rect`, the picture of a Space `width` points wide,
    /// and shows no bar past `end`; `edge` outlines each plate.
    func place(
        _ rect: CGRect,
        of width: CGFloat,
        upTo end: CGFloat = .infinity,
        radius: CGFloat,
        edge: CGColor?
    ) {
        scale = rect.width / max(width, 1)
        frame = rect
        frame.size.width = min(rect.width, max(0, end - rect.minX))
        layer?.cornerRadius = radius
        content.frame = CGRect(origin: .zero, size: rect.size)
        for bar in bars {
            bar.layer.frame = scaled(bar.picture.frame)
            // Boxes have their own shapes.
            bar.edge.isHidden = edge == nil || bar.picture.radius == nil
            bar.edge.frame = scaled(bar.picture.plate)
            bar.edge.cornerRadius = (bar.picture.radius ?? 0) * scale
            bar.edge.borderColor = edge
        }
    }

    private func scaled(_ rect: CGRect) -> CGRect {
        rect.applying(CGAffineTransform(scaleX: scale, y: scale))
    }

    /// The plates as drawn, in this view's coordinates.
    var plates: [CGRect] { bars.map { scaled($0.picture.plate) } }

    /// How many plates have an outline.
    var outlined: Int { bars.count { !$0.edge.isHidden } }

    /// Whether `point`, in this view's coordinates, is on a bar.
    func covers(_ point: CGPoint) -> Bool {
        plates.contains { $0.contains(point) }
    }
}

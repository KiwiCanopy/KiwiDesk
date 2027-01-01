import AppKit
import KiwiDeskCore

/// The dashes inside a window picked up in place (#4528), with its
/// turn in the drop. Never the focus colour: the ring is that.
@MainActor
final class SpaceOverviewPickMark {
    let box = CALayer()
    private let cover = CALayer()
    private let gap = CAShapeLayer()
    private let dashes = CAShapeLayer()
    let badge = SpaceOverviewBadge(side: 18, rim: 0, points: 11)

    private static let inset: CGFloat = 3

    init() {
        for line in [gap, dashes] {
            line.fillColor = nil
            line.lineCap = .butt
        }
        for layer in [cover, gap, dashes, badge.layer] {
            box.addSublayer(layer)
        }
        box.isHidden = true
    }

    /// `free` is the largest part of the window in sight, whose corner
    /// the number takes; nil `number` shows none.
    func draw(
        on rect: CGRect,
        radius: CGFloat,
        free: CGRect,
        number: Int?,
        fades: Bool,
        paint: SpaceOverviewPaint,
        scale: CGFloat
    ) {
        box.isHidden = false
        box.frame = rect
        cover.frame = box.bounds
        cover.backgroundColor = paint.ground
        // Search's own cover is the stronger one.
        cover.opacity = fades ? 0 : 0.35
        let inside = box.bounds.insetBy(dx: Self.inset, dy: Self.inset)
        let round = min(
            max(radius - Self.inset, 0),
            inside.width / 2,
            inside.height / 2
        )
        let hides = inside.width <= 0 || inside.height <= 0
        gap.isHidden = hides
        dashes.isHidden = hides
        guard !hides else { return badge.draw(nil, at: .zero) }
        let path = CGPath(
            roundedRect: inside,
            cornerWidth: max(round, 0),
            cornerHeight: max(round, 0),
            transform: nil
        )
        let width: CGFloat = paint.isStrong ? 3 : 2
        gap.path = path
        gap.strokeColor = paint.ringGap
        gap.lineWidth = width + 2
        dashes.path = path
        dashes.strokeColor = paint.strong
        dashes.lineWidth = width
        dashes.lineDashPattern = [6, 4]
        let shows = free.width >= 30 && free.height >= 30
        badge.draw(
            shows ? number.map(SpaceOverviewBadge.Face.count) : nil,
            at: CGPoint(x: free.maxX - 15, y: free.minY + 15),
            fill: paint.strong,
            ink: paint.ringGap,
            scale: scale
        )
    }

    func hide() { box.isHidden = true }
}

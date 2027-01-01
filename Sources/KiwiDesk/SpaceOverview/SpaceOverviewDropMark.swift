import AppKit
import KiwiDeskCore

/// The line and the tint that say "not dropped yet" (#4528), on a
/// window in its gap and on the two places a swap trades. Part of the
/// window's own layer, so what stands in front of the window stands in
/// front of them too.
struct SpaceOverviewDropMark: Equatable {
    let line: CGColor
    let width: CGFloat
    /// Nil with Increase Contrast, whose line is wider.
    let tint: CGColor?

    init(_ paint: SpaceOverviewPaint) {
        line = paint.ring
        width = paint.isStrong ? 3.5 : 2
        tint = paint.isStrong ? nil : paint.ring.copy(alpha: 0.15)
    }

    @MainActor
    func paint(
        _ layer: CALayer,
        _ frame: CGRect,
        radius: CGFloat,
        opacity: Double = 1
    ) {
        layer.isHidden = false
        layer.frame = frame
        layer.cornerRadius = radius
        layer.borderColor = line
        layer.borderWidth = width
        layer.backgroundColor = tint
        layer.opacity = Float(opacity)
    }
}

/// A held window's empty place (#4528), and in a swap what will stand
/// there: the other window's icon and title, in the middle of what the
/// screen shows of it.
@MainActor
final class SpaceOverviewSlotLayer {
    let box = CALayer()
    private let mark = CALayer()
    let icon = CALayer()
    let text = CALayer()

    /// Below it a place shows its line alone.
    static let withIcon: CGFloat = 28
    static let iconSide: CGFloat = 32

    /// The window that would come here.
    struct Guest {
        let icon: NSImage?
        let title: String
        let ink: CGColor
        let scale: CGFloat
        let mark: SpaceOverviewDropMark
        let opacity: Double
    }

    /// The title as drawn; drawn again only for another.
    private struct Line: Equatable {
        let words: NSAttributedString
        let size: CGSize
        let scale: CGFloat
    }
    private var line: Line?

    init() {
        box.borderWidth = 1
        icon.contentsGravity = .resizeAspect
        for layer in [mark, icon, text] { box.addSublayer(layer) }
    }

    /// `seen` is the part of `rect` the screen shows, in the same
    /// points.
    func draw(
        _ rect: CGRect,
        seen: CGRect,
        radius: CGFloat,
        paint: SpaceOverviewPaint,
        guest: Guest?
    ) {
        box.frame = rect
        box.cornerRadius = radius
        box.borderColor = paint.edge
        box.backgroundColor = paint.ground.copy(alpha: 0.6)
        for layer in [mark, icon, text] { layer.isHidden = true }
        guard let guest else { return }
        guest.mark.paint(
            mark,
            box.bounds,
            radius: radius,
            opacity: guest.opacity
        )
        let part = seen.offsetBy(dx: -rect.minX, dy: -rect.minY)
        let shorter = min(part.width, part.height)
        guard !seen.isNull, shorter >= Self.withIcon else { return }
        let side = min(Self.iconSide, shorter - 8)
        let size = write(guest, in: part)
        let below = size.map { 8 + $0.height } ?? 0
        icon.isHidden = false
        icon.contents = guest.icon
        icon.opacity = Float(guest.opacity)
        icon.frame = CGRect(
            x: (part.midX - side / 2).rounded(),
            y: (part.midY - (side + below) / 2).rounded(),
            width: side,
            height: side
        )
        guard let size else { return }
        text.isHidden = false
        text.opacity = Float(guest.opacity)
        text.frame = CGRect(
            origin: CGPoint(
                x: (part.midX - size.width / 2).rounded(),
                y: icon.frame.maxY + 8
            ),
            size: size
        )
    }

    /// One line of the title, nil where it does not fit below the icon.
    private func write(_ guest: Guest, in part: CGRect) -> CGSize? {
        var form = SpaceOverviewStandIn.Form(part.size, hasTitle: false)
        form.lines = 1
        form.width = min(part.width - 24, 240)
        let height = SpaceOverviewStandIn.lineHeight(form)
        guard form.width >= 40, part.height >= Self.iconSide + 16 + height
        else { return nil }
        let words = SpaceOverviewStandIn.words(guest.title, form, guest.ink)
        let size = SpaceOverviewStandIn.size(of: words, form)
        let wanted = Line(words: words, size: size, scale: guest.scale)
        guard wanted != line else { return size }
        line = wanted
        let image = NSImage(size: size, flipped: true) { rect in
            words.draw(
                with: rect,
                options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
            )
            return true
        }
        text.contentsScale = guest.scale
        text.contents = image.layerContents(forContentsScale: guest.scale)
        return size
    }
}

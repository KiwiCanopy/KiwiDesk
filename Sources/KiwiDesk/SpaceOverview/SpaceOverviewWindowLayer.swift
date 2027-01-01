import AppKit
import KiwiDeskCore

/// One window in the Space overview (#4528): its picture, or what
/// stands in for one with a window's buttons, and search's cover.
@MainActor
final class SpaceOverviewWindowLayer {
    let box = CALayer()
    private let art = CALayer()
    private let standIn = SpaceOverviewStandIn()
    private let buttons = CALayer()
    private let cover = CALayer()
    /// What `buttons` shows; drawn again only for another.
    private(set) var shownButtons:
        (picture: CellPlateButtonsPicture, scale: CGFloat)?
    /// Held as long as the layer shows it.
    private var picture: WindowPicture?

    init() {
        art.masksToBounds = true
        art.contentsGravity = .resize
        art.minificationFilter = .trilinear
        for layer in [standIn.box, buttons, cover] { art.addSublayer(layer) }
        box.addSublayer(art)
    }

    struct Look {
        var radius: CGFloat
        var fades: Bool
        var isLifted: Bool
        /// Set for a plate, which its cell shows in place of the window.
        var isPlate: Bool
        /// Under a window with no picture, and a plate.
        var fill: CGColor
        var edge: CGColor
        var edgeWidth: CGFloat
        /// Drawn at the overview's own scale, which `grow` enlarges.
        var buttons: CellPlateButtonsPicture?
        var grow: CGFloat
        /// A panel over others casts a soft shadow.
        var isRaised: Bool
        var showsPlaceholder: Bool
    }

    /// Replaces the picture it shows; false where it shows none yet,
    /// which `draw` settles.
    func takeNext(_ next: WindowPicture) -> Bool {
        guard picture != nil else { return false }
        picture = next
        art.contents = next.contents
        art.contentsRect = Self.part(of: next, in: art.bounds.size)
        return true
    }

    /// What of `picture` fills `size` unstretched, from its top left,
    /// where the window's title and buttons are (#4576).
    private static func part(
        of picture: WindowPicture,
        in size: CGSize
    ) -> CGRect {
        let whole = picture.size
        let scale = max(
            size.width / max(whole.width, 1),
            size.height / max(whole.height, 1)
        )
        guard scale > 0 else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        return CGRect(
            x: 0,
            y: 0,
            width: min(size.width / (whole.width * scale), 1),
            height: min(size.height / (whole.height * scale), 1)
        )
    }

    /// Cuts what `draw` placed at the top and bottom of its Space: a
    /// vertical Scrolling row's end windows reach into the next one.
    func clip(to space: CGRect) {
        let whole = box.frame
        let top = max(whole.minY, space.minY)
        let bottom = min(whole.maxY, space.maxY)
        guard top > whole.minY || bottom < whole.maxY else { return }
        box.masksToBounds = true
        box.frame = CGRect(
            x: whole.minX,
            y: top,
            width: whole.width,
            height: max(0, bottom - top)
        )
        art.frame.origin.y = whole.minY - top
    }

    func draw(
        _ rect: CGRect,
        picture new: WindowPicture?,
        standIn content: SpaceOverviewStandIn.Content,
        look: Look,
        paint: SpaceOverviewPaint
    ) {
        box.masksToBounds = false
        box.frame = rect
        art.frame = box.bounds
        art.cornerRadius = look.radius
        art.borderColor = look.edge
        art.borderWidth = look.edgeWidth
        let shown = look.isPlate ? nil : new
        picture = shown
        // A stream hands over another surface each time.
        art.contents = shown?.contents
        if let shown {
            art.contentsRect = Self.part(of: shown, in: rect.size)
        }
        let isEmpty = shown == nil
        let draws = !isEmpty || look.isPlate || look.showsPlaceholder
        box.isHidden = !draws
        art.backgroundColor = isEmpty ? look.fill : nil
        standIn.box.isHidden = !isEmpty
        if isEmpty {
            standIn.draw(content, on: rect.size, isLifted: look.isLifted)
        }
        drawButtons(isEmpty ? look.buttons : nil, content, rect.size, look)
        cover.frame = art.bounds
        cover.backgroundColor = paint.ground
        cover.opacity = look.fades ? 0.65 : 0
        box.shadowOpacity = look.isLifted || look.isRaised ? 0.4 : 0
        guard box.shadowOpacity > 0 else { return }
        box.shadowRadius = look.isLifted ? 22 : 14
        box.shadowOffset = CGSize(width: 0, height: look.isLifted ? 12 : 5)
        box.shadowPath = CGPath(
            roundedRect: box.bounds,
            cornerWidth: min(look.radius, rect.width / 2),
            cornerHeight: min(look.radius, rect.height / 2),
            transform: nil
        )
    }

    /// In the panel's own corner, whatever covers it. In the hand and
    /// as the Spaces grow, the one picture scales with it.
    private func drawButtons(
        _ picture: CellPlateButtonsPicture?,
        _ content: SpaceOverviewStandIn.Content,
        _ size: CGSize,
        _ look: Look
    ) {
        let rest = content.room.size
        let place = picture?.frame(on: rest, clearOf: standIn.parts)
        buttons.isHidden = place == nil
        guard let picture, let place, rest.width > 0 else { return }
        let share = look.isLifted ? size.width / rest.width : look.grow
        buttons.frame = place.applying(
            CGAffineTransform(scaleX: share, y: share)
        )
        guard
            shownButtons?.picture != picture
                || shownButtons?.scale != content.scale
        else { return }
        shownButtons = (picture, content.scale)
        buttons.contentsScale = content.scale
        buttons.contents = picture.image()
            .layerContents(forContentsScale: content.scale)
    }
}

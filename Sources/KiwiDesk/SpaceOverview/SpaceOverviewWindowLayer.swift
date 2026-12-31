import AppKit
import KiwiDeskCore

/// One window in the Space overview (#4528): its picture, or a plate
/// with its app's icon where there is none, and search's cover.
@MainActor
final class SpaceOverviewWindowLayer {
    let box = CALayer()
    private let art = CALayer()
    private let icon = CALayer()
    private let cover = CALayer()
    /// Held as long as the layer shows it.
    private var picture: WindowPicture?

    init() {
        art.masksToBounds = true
        art.contentsGravity = .resize
        art.minificationFilter = .trilinear
        art.borderWidth = 0.5
        icon.contentsGravity = .resizeAspect
        for layer in [icon, cover] { art.addSublayer(layer) }
        box.addSublayer(art)
    }

    struct Look {
        var radius: CGFloat
        var fades: Bool
        var isLifted: Bool
        /// Set for a plate, which its cell shows in place of the window.
        var plate: CGColor?
        var showsPlaceholder: Bool
    }

    /// Replaces the picture it shows; false where it shows none yet,
    /// which `draw` settles.
    func takeNext(_ next: WindowPicture) -> Bool {
        guard picture != nil else { return false }
        picture = next
        art.contents = next.contents
        return true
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
        icon image: NSImage?,
        look: Look,
        paint: SpaceOverviewPaint
    ) {
        box.masksToBounds = false
        box.frame = rect
        art.frame = box.bounds
        art.cornerRadius = look.radius
        art.borderColor = paint.edge
        let shown = look.plate == nil ? new : nil
        picture = shown
        // A stream hands over another surface each time.
        art.contents = shown?.contents
        let isEmpty = shown == nil
        let draws = !isEmpty || look.plate != nil || look.showsPlaceholder
        box.isHidden = !draws
        art.backgroundColor = isEmpty ? look.plate ?? paint.ground : nil
        icon.isHidden = !isEmpty
        if isEmpty {
            icon.contents = image
            let side = min(64, min(rect.width, rect.height) * 0.4)
            icon.frame = CGRect(
                x: (rect.width - side) / 2,
                y: (rect.height - side) / 2,
                width: side,
                height: side
            )
        }
        cover.frame = art.bounds
        cover.backgroundColor = paint.ground
        cover.opacity = look.fades ? 0.65 : 0
        box.shadowOpacity = look.isLifted ? 0.4 : 0
        guard look.isLifted else { return }
        box.shadowRadius = 22
        box.shadowOffset = CGSize(width: 0, height: 12)
        box.shadowPath = CGPath(
            roundedRect: box.bounds,
            cornerWidth: min(look.radius, rect.width / 2),
            cornerHeight: min(look.radius, rect.height / 2),
            transform: nil
        )
    }
}

import AppKit
import KiwiDeskCore

/// The line at the bottom, and beside it the way to window pictures
/// where macOS allows none.
extension SpaceOverviewView {
    private static let lineHeight: CGFloat = 22
    private static let entryGap: CGFloat = 8

    func drawLine() {
        guard showsLine else {
            line.isHidden = true
            entry.isHidden = true
            return
        }
        let face = ShelfChipView.Face(
            SpaceOverviewLine.parts(model),
            isBold: false,
            height: Self.lineHeight
        )
        let shows = !face.parts.isEmpty
        let most = bounds.width - 40
        let width = min(line.width(face, in: look), most)
        let entryFace = ShelfChipView.Face(
            SpaceOverviewLine.entry,
            height: Self.lineHeight
        )
        let offers = shows && model.offersPictures
        let entryWidth =
            offers ? min(entry.width(entryFace, in: look), most) : 0
        let isBeside = width + Self.entryGap + entryWidth <= most
        let row = offers && isBeside ? Self.entryGap + entryWidth : 0
        let y = bounds.height - 16 - Self.lineHeight
        let x = (bounds.width - width - row) / 2
        // Over a bar at the bottom, on the panels' own Fill (#4528).
        let raised = art.mode == .panels
        place(
            line,
            face,
            CGRect(x: x, y: y, width: width, height: Self.lineHeight),
            shows ? model.chrome.x : 0,
            look: raised ? SpaceOverviewSurface.solid(look) : nil
        )
        raise(line, raised)
        place(
            entry,
            entryFace,
            CGRect(
                x: isBeside
                    ? x + width + Self.entryGap
                    : (bounds.width - entryWidth) / 2,
                y: isBeside ? y : y - Self.entryGap - Self.lineHeight,
                width: entryWidth,
                height: Self.lineHeight
            ),
            offers ? model.chrome.x : 0,
            look: raised ? SpaceOverviewSurface.solid(look) : nil
        )
        raise(entry, raised)
        // It takes a press, as the line does not.
        entry.outline =
            isOnEntry
            ? .init(paint.hover, width: 1.5) : .init(paint.edge)
    }

    /// Gives a chip over a bar the shadow of a floating panel.
    private func raise(_ chip: ShelfChipView, _ raised: Bool) {
        guard let layer = chip.layer else { return }
        layer.shadowOpacity = raised ? 0.25 : 0
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 3)
        layer.shadowPath =
            raised
            ? CGPath(
                roundedRect: chip.bounds,
                cornerWidth: min(chip.cornerRadius, chip.bounds.width / 2),
                cornerHeight: min(chip.cornerRadius, chip.bounds.height / 2),
                transform: nil
            ) : nil
    }
}

import AppKit
import KiwiDeskCore

/// Each Space's own bars, over its windows and under its name.
extension SpaceOverviewView {
    /// The share of a bar left while a search goes on: it holds no
    /// match.
    private static let searchAlpha: CGFloat = 0.35

    func drawShelves(_ geometry: SpaceOverviewGeometry) {
        let alive = Set(
            column.spaces.filter { !$0.bars.pictures.isEmpty }.map(\.id)
        )
        for (id, box) in shelfBoxes where !alive.contains(id) {
            box.removeFromSuperview()
            shelfBoxes[id] = nil
        }
        for (index, space) in column.spaces.enumerated() {
            let rect = geometry.rect(index)
            guard rect.intersects(bounds) else {
                shelfBoxes[space.id]?.isHidden = true
                continue
            }
            guard !space.bars.pictures.isEmpty else { continue }
            let box = shelfBox(of: space)
            box.show(space.bars.pictures)
            box.isHidden = false
            box.place(
                rect,
                of: space.bounds.width,
                upTo: column.fullScreenEdge(index, geometry),
                radius: plateRadius(space, geometry) * (1 - geometry.zoom),
                edge: art.mode == .panels ? surface.edge : nil
            )
            // Never the names' fade: the picture of the desk starts
            // with its bars.
            box.alphaValue =
                space.grow.x * (model.query.isEmpty ? 1 : Self.searchAlpha)
        }
    }

    private func shelfBox(
        of space: SpaceOverviewSpace
    ) -> SpaceOverviewShelfBox {
        if let box = shelfBoxes[space.id] { return box }
        let box = SpaceOverviewShelfBox()
        shelfBoxes[space.id] = box
        shelves.addSubview(box)
        return box
    }
}

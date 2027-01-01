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
                // A full-screen window slid in has no bar over it.
                upTo: fullScreenEdge(space, index, geometry),
                radius: plateRadius(space, geometry) * (1 - geometry.zoom),
                edge: art.mode == .panels ? surface.edge : nil
            )
            // Never the names' fade: the picture of the desk starts
            // with its bars.
            box.alphaValue =
                space.grow.x * (model.query.isEmpty ? 1 : Self.searchAlpha)
        }
    }

    /// Where the first full-screen window of the row stands.
    private func fullScreenEdge(
        _ space: SpaceOverviewSpace,
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) -> CGFloat {
        space.windows.compactMap { window -> CGFloat? in
            guard case .fullScreen = window.place,
                let frame = space.drawn[window.id]
            else { return nil }
            return geometry.rect(frame, in: index, pan: space.pan.x).minX
        }
        .min() ?? .infinity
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

    /// The Space whose bar is under `point`: a press there is one
    /// beside its windows, whichever stands beneath.
    func shelfSpace(at point: CGPoint) -> Int? {
        column.spaces.firstIndex { space in
            guard let box = shelfBoxes[space.id], !box.isHidden else {
                return false
            }
            return box.frame.contains(point)
                && box.covers(
                    CGPoint(
                        x: point.x - box.frame.minX,
                        y: point.y - box.frame.minY
                    )
                )
        }
    }
}

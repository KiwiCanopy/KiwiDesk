import CoreGraphics
import KiwiDeskCore

/// Where a Space's bars stand for the pointer (#4528).
extension SpaceOverviewColumn {
    /// The Space whose bar is under `point`: a press or a drop there is
    /// one beside its windows, whichever stands beneath.
    func barSpace(at point: CGPoint) -> Int? {
        let geometry = geometry
        return spaces.indices.first { index in
            let space = spaces[index]
            return geometry.rect(index).contains(point)
                && point.x < fullScreenEdge(index, geometry)
                && space.bars.pictures.contains {
                    geometry.rect($0.plate, in: index, pan: 0).contains(point)
                }
        }
    }

    /// Where the first full-screen window of the row stands: slid in,
    /// it has no bar over it.
    func fullScreenEdge(
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) -> CGFloat {
        let space = spaces[index]
        return space.windows.compactMap { window -> CGFloat? in
            guard case .fullScreen = window.place,
                let frame = space.drawn[window.id]
            else { return nil }
            return geometry.rect(frame, in: index, pan: space.pan.x).minX
        }
        .min() ?? .infinity
    }
}

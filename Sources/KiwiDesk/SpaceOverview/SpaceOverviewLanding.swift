import CoreGraphics
import KiwiDeskCore

/// Where a drop in the Space overview goes (#4528).
enum SpaceOverviewLanding: Equatable {
    case beside(WindowID, NeighborSide, SpaceID)
    case swap(WindowID, SpaceID)
    /// Into the Space, where its layout puts a new window.
    case space(SpaceID)

    var space: SpaceID {
        switch self {
        case .beside(_, _, let space), .swap(_, let space),
            .space(let space):
            space
        }
    }

    var target: WindowID? {
        switch self {
        case .beside(let id, _, _), .swap(let id, _): id
        case .space: nil
        }
    }

    var slot: KiwiCore.OverviewSlot? {
        guard case .beside(let id, let side, _) = self else { return nil }
        return .init(id, side)
    }
}

extension SpaceOverviewColumn {
    /// The gap between two windows is the nearer one's up to here.
    private static let gapReach: CGFloat = 8

    /// What lies under `point`, from the screen's top left, on the
    /// layout at rest: room made for a drop moves nothing it reads.
    /// The `held` windows are in the hand, not at their places; `now`
    /// is the landing before, which gives way a little later.
    func landing(
        at point: CGPoint,
        held: [WindowID],
        now: SpaceOverviewLanding?
    ) -> SpaceOverviewLanding? {
        if let index = barSpace(at: point) { return .space(spaces[index].id) }
        let geometry = geometry
        for (index, space) in spaces.enumerated() {
            let area = geometry.rect(index)
            let places = space.atRest.compactMap {
                window -> (window: SpaceOverviewSpace.Window, rect: CGRect)? in
                guard !held.contains(window.id), let frame = window.frame
                else { return nil }
                return (
                    window,
                    geometry.cut(frame, in: index, pan: space.pan.x)
                )
            }
            let under =
                places.last { $0.rect.contains(point) }
                ?? (area.contains(point) ? Self.nearest(point, places) : nil)
            if let under {
                return landing(on: under, at: point, in: space.id, held, now)
            }
            if area.contains(point) { return .space(space.id) }
        }
        // The gap around a Space counts as it, not the empty sides.
        return geometry.band(at: point.y).flatMap { index in
            let rect = geometry.rect(index).insetBy(dx: -20, dy: 0)
            return point.x >= rect.minX && point.x <= rect.maxX
                ? .space(spaces[index].id) : nil
        }
    }

    private static func nearest(
        _ point: CGPoint,
        _ places: [(window: SpaceOverviewSpace.Window, rect: CGRect)]
    ) -> (window: SpaceOverviewSpace.Window, rect: CGRect)? {
        places.filter { !$0.window.isFloating }
            .map { ($0, distance(point, $0.rect)) }
            .filter { $0.1 <= gapReach }
            .min { $0.1 < $1.1 }?.0
    }

    private static func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let x = max(rect.minX - point.x, point.x - rect.maxX, 0)
        let y = max(rect.minY - point.y, point.y - rect.maxY, 0)
        return hypot(x, y)
    }

    /// An edge where the layout has one there, else the whole window.
    private func landing(
        on place: (window: SpaceOverviewSpace.Window, rect: CGRect),
        at point: CGPoint,
        in space: SpaceID,
        _ held: [WindowID],
        _ now: SpaceOverviewLanding?
    ) -> SpaceOverviewLanding {
        let id = place.window.id
        // A row's end window is measured on what the screen shows.
        let seen = place.rect.intersection(
            CGRect(origin: .zero, size: frame.size)
        )
        guard let flow = place.window.flow, !seen.isNull else {
            return .swap(id, space)
        }
        let before: DropFlow.Drop? =
            switch now {
            case .beside(id, let side, space): .beside(side)
            case .swap(id, space): .swap
            default: nil
            }
        let drop = flow.drop(
            at: CGPoint(
                x: min(max(point.x - seen.minX, 0), seen.width),
                y: min(max(point.y - seen.minY, 0), seen.height)
            ),
            in: seen.size,
            swaps: held.count == 1,
            holding: before
        )
        return switch drop {
        case .beside(let side): .beside(id, side, space)
        case .swap: .swap(id, space)
        }
    }
}

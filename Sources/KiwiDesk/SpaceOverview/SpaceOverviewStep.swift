import CoreGraphics
import KiwiDeskCore

/// Where an arrow goes in the Space overview (#4528): the nearest
/// window that way, and past a "+n" the first window behind it, as
/// `focus` steps on the desk.
@MainActor
enum SpaceOverviewStep {
    enum Way: Equatable, CaseIterable {
        case left, right, up, down

        var end: OverflowMark.End {
            switch self {
            case .left: .left
            case .right: .right
            case .up: .top
            case .down: .bottom
            }
        }

        var isSideways: Bool { self == .left || self == .right }
    }

    /// The window beside `from` in its Space, nil at the Space's edge.
    static func next(
        from id: WindowID,
        _ way: Way,
        in space: SpaceOverviewSpace
    ) -> WindowID? {
        if space.line.mode == .monocle, way.isSideways {
            return listed(from: id, by: way == .right ? 1 : -1, in: space)
        }
        if let mark = space.marks.first(where: {
            $0.anchor == id && $0.end == way.end
        }) {
            return mark.windows.first
        }
        guard let from = space.window(id)?.frame else { return nil }
        let there = space.windows.compactMap {
            window -> (WindowID, CGFloat)? in
            guard window.id != id, let frame = window.frame,
                lies(frame, way, of: from)
            else { return nil }
            return (
                window.id,
                hypot(frame.midX - from.midX, frame.midY - from.midY)
            )
        }
        return there.min { $0.1 < $1.1 }?.0
    }

    /// Monocle steps every window it lists.
    private static func listed(
        from id: WindowID,
        by step: Int,
        in space: SpaceOverviewSpace
    ) -> WindowID? {
        let all = space.listed.filter { space.window($0) != nil }
        guard let index = all.firstIndex(of: id),
            all.indices.contains(index + step)
        else { return nil }
        return all[index + step]
    }

    /// Whether `frame` lies `way` of `from`, sharing its row or
    /// column.
    private static func lies(
        _ frame: CGRect,
        _ way: Way,
        of from: CGRect
    ) -> Bool {
        let row = frame.maxY > from.minY + 1 && frame.minY < from.maxY - 1
        let column = frame.maxX > from.minX + 1 && frame.minX < from.maxX - 1
        return switch way {
        case .left: row && frame.midX < from.midX - 1
        case .right: row && frame.midX > from.midX + 1
        case .up: column && frame.midY < from.midY - 1
        case .down: column && frame.midY > from.midY + 1
        }
    }
}

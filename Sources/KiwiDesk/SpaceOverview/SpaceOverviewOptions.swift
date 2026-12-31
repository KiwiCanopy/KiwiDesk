import CoreGraphics
import KiwiDeskCore

/// How the Space overview draws (#4528), read once per opening.
struct SpaceOverviewOptions: Equatable {
    /// A Space's height: a share of its screen's, or points.
    enum Size: Equatable {
        case share(CGFloat)
        case points(CGFloat)
    }

    var size = Size.share(SpaceOverviewGeometry.defaultShare)
    var showsNames = true

    func height(on screen: CGFloat) -> CGFloat {
        switch size {
        case .share(let share): screen * share
        case .points(let points): min(points, screen)
        }
    }

    var gap: CGFloat {
        showsNames
            ? SpaceOverviewGeometry.namedGap
            : SpaceOverviewGeometry.plainGap
    }
}

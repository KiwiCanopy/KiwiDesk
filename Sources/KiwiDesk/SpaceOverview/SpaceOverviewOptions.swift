import CoreGraphics
import KiwiDeskCore

/// How the Space overview draws (#4528), read once per opening.
struct SpaceOverviewOptions: Equatable {
    var size = SpaceOverviewSize.byDefault
    var showsNames = true
    var screens = SpaceOverviewScreens.all

    init() {}

    init(_ settings: AppWideSettings) {
        size = settings.spaceOverviewSize
        showsNames = settings.spaceOverviewShowNames
        screens = settings.spaceOverviewScreens
    }

    /// The screens of `screens` the overview covers: the one under the
    /// pointer alone, or the main one while the pointer is on none.
    func covered(
        _ screens: [DesktopOverview.Screen]
    ) -> [DesktopOverview.Screen] {
        guard self.screens == .pointer else { return screens }
        let one =
            screens.first(where: \.isHere)
            ?? screens.first(where: \.isMain) ?? screens.first
        return one.map { [$0] } ?? []
    }

    func height(on screen: CGFloat) -> CGFloat { size.height(on: screen) }

    var gap: CGFloat {
        showsNames
            ? SpaceOverviewGeometry.namedGap
            : SpaceOverviewGeometry.plainGap
    }
}

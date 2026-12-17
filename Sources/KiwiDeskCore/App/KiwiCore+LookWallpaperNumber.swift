import Foundation

/// A look's own pictures on a desk of another size (#3954). They are
/// stored by screen number, and a number is only the screen's among
/// as many screens: alone, every monitor is Screen 1. So each monitor
/// is looked up in a saved setup of the size they were stored for.
extension KiwiCore {
    /// `wallpaper` keyed by the numbers the connected screens hold
    /// now. Reads the profile files where the counts differ, so a
    /// caller asks once. Never stored: a look keeps its own numbers.
    func renumbered(_ wallpaper: LookWallpaper) -> LookWallpaper {
        guard case .perScreen(let map) = wallpaper,
            let count = map.keys.max(),
            let lowest = map.min(by: { $0.key < $1.key })?.value
        else { return wallpaper }
        let displays = state.workspaces.allDisplays
        guard !displays.isEmpty, displays.count != count else {
            return wallpaper
        }
        let held = heldNumbers(of: displays, count: count)
        // No setup of that size knows any of these screens, so the
        // live numbers are all there is to go by.
        guard !held.isEmpty else { return wallpaper }
        var result: [Int: String] = [:]
        for (number, display) in numberedScreens(displays) {
            result[number] = held[display.id].flatMap { map[$0] } ?? lowest
        }
        return .perScreen(result)
    }

    /// The number each of `displays` holds in a saved setup of
    /// `count` screens: the worn profile's setups first, then the one
    /// holding the most of these screens, so two screens rarely take
    /// their numbers from two setups. A screen none knows is left out.
    private func heldNumbers(
        of displays: [Display],
        count: Int
    ) -> [DisplayID: Int] {
        // An apply installs the look before its profile is live.
        let worn = (desktopMemory.installing?.arrangement ?? liveArrangement)?
            .profileName
        let setups = profiles.allProfiles().flatMap { profile in
            profile.monitorSets
                .filter { $0.monitors.count == count }
                .map {
                    (
                        own: profile.name == worn,
                        numbers: Self.numbered(displays, in: $0.order)
                    )
                }
        }
        var result: [DisplayID: Int] = [:]
        let ranked = setups.enumerated().sorted { a, b in
            if a.element.own != b.element.own { return a.element.own }
            let (left, right) = (
                a.element.numbers.count, b.element.numbers.count
            )
            return left == right ? a.offset < b.offset : left > right
        }
        for setup in ranked {
            for (number, display) in setup.element.numbers
            where result[display.id] == nil {
                result[display.id] = number
            }
        }
        return result
    }
}

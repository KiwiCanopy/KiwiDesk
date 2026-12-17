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
    /// `count` screens, the worn profile's setups before any other's.
    /// A screen none knows is left out.
    private func heldNumbers(
        of displays: [Display],
        count: Int
    ) -> [DisplayID: Int] {
        // An apply installs the look before its profile is live.
        let worn = incomingArrangement?.profileName
        let own = worn.flatMap(monitorSets) ?? []
        var result = Self.numbers(of: displays, in: own, count: count)
        guard result.count < displays.count else { return result }
        let others = profiles.allProfiles().flatMap(\.monitorSets)
        result.merge(
            Self.numbers(of: displays, in: others, count: count)
        ) { own, _ in own }
        return result
    }

    /// The setups of the profile `name`, the live one's without a
    /// file read.
    private func monitorSets(of name: String) -> [MonitorSet]? {
        if let live = profiles.active, live.name == name {
            return live.monitorSets
        }
        return try? profiles.read(name: name).monitorSets
    }

    /// The numbers `sets` of `count` screens give `displays`, the set
    /// holding the most of them first, so two screens rarely take
    /// their numbers from two sets.
    private static func numbers(
        of displays: [Display],
        in sets: [MonitorSet],
        count: Int
    ) -> [DisplayID: Int] {
        let ranked =
            sets
            .filter { $0.monitors.count == count }
            .map { numbered(displays, in: $0.order) }
            .enumerated()
            .sorted {
                let (a, b) = ($0.element.count, $1.element.count)
                return a == b ? $0.offset < $1.offset : a > b
            }
        var result: [DisplayID: Int] = [:]
        for (number, display) in ranked.flatMap(\.element)
        where result[display.id] == nil {
            result[display.id] = number
        }
        return result
    }
}

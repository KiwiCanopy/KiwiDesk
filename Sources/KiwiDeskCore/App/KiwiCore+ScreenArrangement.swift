import Foundation

/// Which Spaces a profile puts on which connected screen (#3644): its
/// own pins at a count it knows, else the suggestion
/// (`ScreenOrder.suggesting`), with the arrangement Later ran for the
/// session over either. Every reader of a profile's pins on the
/// connected screens takes `arrangement(of:in:)`, through
/// `runtimePins(of:)` where it applies them.
extension KiwiCore {
    /// `profile`'s pins at `order`'s count, numbered in `order`. A
    /// Space the profile lost since Later ran has none (#3992).
    public func arrangement(
        of profile: Profile,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        let declared = profile.declaredSpaces
        return arrangement(
            name: profile.name,
            pins: profile.spaceMonitorMap,
            sets: profile.monitorSets,
            counts: profile.screenCounts,
            in: order
        ).filter { declared.contains($0.key) }
    }

    /// The live profile's arrangement from its adoption state, never
    /// the file (#1245).
    func arrangement(
        of active: ActiveProfile,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        arrangement(
            name: active.name,
            pins: active.screenPins,
            sets: active.monitorSets,
            counts: active.screenCounts,
            in: order
        )
    }

    private func arrangement(
        name: String,
        pins: ScreenPins,
        sets: [MonitorSet],
        counts: Set<Int>,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        if let later = sessionArrangement(for: name, count: order.count) {
            return later
        }
        return Self.arrangement(
            pins: pins,
            sets: sets,
            counts: counts,
            in: order
        )
    }

    /// `profile`'s pins as its file alone gives them, without Later's.
    func storedArrangement(
        of profile: Profile,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        Self.arrangement(
            pins: profile.spaceMonitorMap,
            sets: profile.monitorSets,
            counts: profile.screenCounts,
            in: order
        )
    }

    private static func arrangement(
        pins: ScreenPins,
        sets: [MonitorSet],
        counts: Set<Int>,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        guard !counts.contains(order.count) else {
            return order.view(of: pins)
        }
        return order.suggesting(pins, sets: sets, counts: counts)
    }

    /// Later's arrangement for `name` on the connected screens; nil
    /// for another profile or another setup.
    func sessionArrangement(
        for name: String,
        count: Int
    ) -> [SpaceID: ScreenSlotKey]? {
        guard let stored = profiles.sessionArrangement,
            stored.profile == name,
            stored.screens.count == count,
            MonitorSet(monitors: stored.screens).matches(liveFingerprints)
        else { return nil }
        return stored.pins
    }

    /// Ends Later's arrangement for `name`, nil for whichever
    /// profile it is: a Save that stored it, Use, and every end of
    /// the session's screen order.
    func endSessionArrangement(for name: String?) {
        guard let stored = profiles.sessionArrangement,
            name == nil || stored.profile == name
        else { return }
        profiles.sessionArrangement = nil
    }

    /// Runs `pins` as `name`'s arrangement on the connected screens
    /// for the session; nil ends it.
    func setSessionArrangement(
        _ pins: [SpaceID: ScreenSlotKey]?,
        for name: String
    ) {
        profiles.sessionArrangement = pins.map {
            SessionArrangement(
                profile: name,
                screens: MonitorSet(monitors: liveFingerprints).sortedKey,
                pins: $0
            )
        }
    }
}

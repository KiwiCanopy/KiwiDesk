import Foundation

/// Which Spaces a profile puts on which connected screen (#3644): its
/// own pins at a count it knows, else the suggestion
/// (`ScreenOrder.suggesting`), with the arrangement Later ran for the
/// session over either. Every reader of a profile's pins on the
/// connected screens takes `arrangement(of:in:)`, through
/// `runtimePins(of:)` where it applies them.
extension KiwiCore {
    /// `profile`'s pins at `order`'s count, numbered in `order`.
    public func arrangement(
        of profile: Profile,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        arrangement(
            name: profile.name,
            pins: profile.spaceMonitorMap,
            sets: profile.monitorSets,
            counts: profile.screenCounts,
            debt: profile.planDebt,
            in: order
        )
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
            debt: active.planDebt,
            in: order
        )
    }

    private func arrangement(
        name: String,
        pins: ScreenPins,
        sets: [MonitorSet],
        counts: Set<Int>,
        debt: PlanDebt,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        if let later = sessionArrangement(for: name, count: order.count) {
            return later
        }
        guard !counts.contains(order.count) else {
            return crossing(order.view(of: pins), debt: debt, in: order)
        }
        // A Space still on the Main list follows main at a count the
        // profile does not know, as the role did (#3805, #3803).
        return order.suggesting(pins, sets: sets, counts: counts)
            .filter { !debt.mains.contains($0.key) }
    }

    /// `view` as the #3805 crossing leaves it on the connected screens.
    func crossing(
        _ view: [SpaceID: ScreenSlotKey],
        debt: PlanDebt,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        debt.crossing(
            view,
            in: order,
            displays: state.workspaces.allDisplays,
            mainID: PositionalDisplays.liveMainID
        )
    }

    /// Ends `profile`'s #3805 debt at the connected count: stores the
    /// crossed pins through the pin-store door, which ends it, and
    /// writes the file. The profile as written; as handed where
    /// nothing is owed or the write fails, whose next apply crosses
    /// again. Every applier of a profile's pins calls it beside
    /// `runtimePins(of:)` (`PlanCrossingSeamTests`), never inside it:
    /// a read never writes.
    func crossOwedPlan(_ profile: Profile) -> Profile {
        let order = screenOrder(for: profile)
        guard profile.owesPlan(count: order.count),
            profile.knows(count: order.count)
        else { return profile }
        var crossed = profile
        crossed.takePins(
            crossing(
                order.view(of: profile.spaceMonitorMap),
                debt: profile.planDebt,
                in: order
            ),
            through: order
        )
        guard let written = try? profiles.write(crossed) else {
            onLog("plan crossing: could not write '\(profile.name)'")
            return profile
        }
        return written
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

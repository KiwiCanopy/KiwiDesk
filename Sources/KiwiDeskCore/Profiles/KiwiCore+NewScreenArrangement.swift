import Foundation

/// The New Screen Setup window's answers that carry an arrangement
/// (#3644): which Spaces the picked profile puts on which connected
/// screen. Use stores it, Later runs it for the session.
extension KiwiCore {
    /// The arrangement the window shows for `name` in `order`: its own
    /// pins where it knows the connected count, else the suggestion.
    /// Empty for the Standard (nil), which composes its own.
    public func newScreenSetupArrangement(
        for name: String?,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenSlotKey] {
        guard let name, let profile = try? profiles.read(name: name)
        else { return [:] }
        return arrangement(of: profile, in: order)
    }

    /// The New Screen Setup window's Use (#3648): stores the
    /// connected setup under `name` in `order` — the numbers the
    /// window showed — with `arrangement` as the profile's pins at
    /// that count (nil: what the window showed unedited), takes the
    /// setup from any other holder and records it last used. Use
    /// adds a count the profile does not know (#3644 ▸ data-model
    /// ruling 1). A profile not live loads as `load_profile` does;
    /// the live one takes the setup in place, as the Profiles page's
    /// pick does, so its temporary Spaces and unsaved changes stay.
    /// Only `alwaysUse` makes it this Mac's default for the count
    /// (previews ruling 5). Returns the profiles that lost the
    /// setup.
    @discardableResult
    public func useForNewScreens(
        named name: String,
        order: ScreenOrder,
        arrangement chosen: [SpaceID: ScreenSlotKey]? = nil,
        alwaysUse: Bool
    ) throws -> [String] {
        try checkNewScreensOrder(order)
        var profile = try profiles.read(name: name)
        let live = liveFingerprints
        let pins = chosen ?? arrangement(of: profile, in: order)
        try checkArrangement(pins, of: profile, in: order)
        // The count's admission: Use is one of its two doors (#3644).
        profile.upsert(
            MonitorSet(monitors: order.fingerprints),
            reordering: true
        )
        profile.takePins(pins, through: order)
        try profiles.write(profile)
        if profiles.sessionArrangement?.profile == name {
            profiles.sessionArrangement = nil
        }
        let released: [String]
        if profiles.currentName == name {
            refitLiveScreenOrder()
            released = try claimMonitorSet(live, for: name)
        } else {
            released = try loadProfile(named: name)
        }
        if alwaysUse {
            try profiles.setDefault(name: name, count: live.count)
        }
        return released
    }

    /// The window's Later (#3644 ▸ previews ruling 1): runs `name`
    /// on the connected screens in `order` with `arrangement` (nil:
    /// what the window showed unedited) for this session alone —
    /// nothing is stored, claimed or recorded. Nil `name` runs the
    /// Standard composed for these screens.
    public func laterForNewScreens(
        named name: String?,
        order: ScreenOrder,
        arrangement chosen: [SpaceID: ScreenSlotKey]? = nil
    ) throws {
        try checkNewScreensOrder(order)
        guard let name else {
            let displays = state.workspaces.allDisplays
            guard
                let composed = composeMonitorChangeFallback(
                    displays: displays
                )
            else { throw NewScreenSetupRefusal.noStandard }
            apply(composed: composed, forceRetile: false)
            return
        }
        let profile = try profiles.read(name: name)
        let pins = chosen ?? arrangement(of: profile, in: order)
        try checkArrangement(pins, of: profile, in: order)
        profiles.setSessionScreenOrder(order, for: name)
        setSessionArrangement(pins, for: name)
        if profiles.currentName == name {
            syncAreaSplits()
            spacePins = keepingPins(
                of: Set(liveTemporarySpaces),
                over: runtimePins(of: profile)
            )
            resolveSpaceDisplays()
            retile()
            emitSpaceChange()
        } else {
            apply(profile: profile, cause: .monitorChange)
        }
        profiles.markDirty()
        onLog("new screen setup: later runs '\(name)' for the session")
    }

    /// Refuses an arrangement that is not `profile`'s at `order`'s
    /// count: every number one of `order`'s, every Space one it
    /// declares.
    func checkArrangement(
        _ pins: [SpaceID: ScreenSlotKey],
        of profile: Profile,
        in order: ScreenOrder
    ) throws {
        let declared = profile.declaredSpaces
        guard
            pins.allSatisfy({
                order.holds($0.value) && declared.contains($0.key)
            })
        else { throw NewScreenSetupRefusal.arrangementInvalid }
    }
}

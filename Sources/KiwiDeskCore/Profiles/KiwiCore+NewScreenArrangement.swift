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
    /// ruling 1); at a count it knows, its Spaces stay where they
    /// are and only the numbers move, so an arrangement other than
    /// the stored one is refused (#3644 ▸ ruling 2026-12-03). A
    /// profile not live loads as `load_profile` does; the live one
    /// takes the setup in place, as the Profiles page's pick does,
    /// so its temporary Spaces and unsaved changes stay. Only
    /// `alwaysUse` makes it this Mac's default for the count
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
        let profile = try profiles.read(name: name)
        let pins = try admittedArrangement(chosen, of: profile, in: order)
        return try storeForNewScreens(
            profile,
            order: order,
            arrangement: pins,
            alwaysUse: alwaysUse
        )
    }

    /// Use's store, past the stored-arrangement refusal: Copy… lands
    /// here, since a copy's arrangement is its own to place. Checks
    /// the order itself, as every door that claims a setup does.
    /// Adds the seeds the window drew to the profile (#3802): into
    /// the file ahead of a load, so the switch keeps them, and
    /// through the live-write door where the profile is live.
    @discardableResult
    func storeForNewScreens(
        _ stored: Profile,
        order: ScreenOrder,
        arrangement pins: [SpaceID: ScreenSlotKey],
        alwaysUse: Bool
    ) throws -> [String] {
        try checkNewScreensOrder(order)
        var profile = stored
        let name = profile.name
        let live = liveFingerprints
        try checkArrangement(pins, of: profile, in: order)
        let seeds = newScreenSetupScreens(
            for: name,
            in: order,
            arrangement: pins
        ).compactMap { screen in screen.seed.map { ($0, screen.display) } }
        let inPlace = profiles.currentName == name
        // Use is one of the three doors that admit a count (#3644,
        // #3768).
        profile.upsert(
            MonitorSet(monitors: order.fingerprints),
            arrangement: pins,
            shownIn: order
        )
        if !inPlace {
            for (seed, display) in seeds {
                let added = addedSeed(
                    seed,
                    on: display,
                    in: order,
                    after: profile.orderedSpaces.last
                )
                profile.apply(
                    .addSpace(seed, added),
                    monitors: order.fingerprints
                )
            }
        }
        try profiles.write(profile)
        endSessionArrangement(for: name)
        let released: [String]
        if inPlace {
            refitLiveScreenOrder()
            released = try claimMonitorSet(live, for: name)
            for (seed, _) in seeds { _ = addToProfile(seed) }
        } else {
            released = try loadProfile(named: name)
        }
        if alwaysUse {
            try profiles.setDefault(name: name, count: live.count)
        }
        return released
    }

    /// Seed `id` as the profile lists it: after `after`, in its live
    /// layout, pinned to `display`'s number in `order`.
    private func addedSeed(
        _ id: SpaceID,
        on display: Display,
        in order: ScreenOrder,
        after: SpaceID?
    ) -> AddedSpace {
        AddedSpace(
            after: after,
            mode: state.workspaces[id]?.mode ?? .bsp,
            pin: order.slot(of: ScreenAreaKey(parsing: display.fingerprint)),
            icon: tiler.settings.spaceIcons[id]
        )
    }

    /// The window's Later (#3644 ▸ previews ruling 1): runs `name`
    /// on the connected screens in `order` with `arrangement` (nil:
    /// what the window showed unedited; at a count the profile knows,
    /// its stored one alone) for this session —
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
        let pins = try admittedArrangement(chosen, of: profile, in: order)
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

    /// Whether `profile` stores an arrangement for `order`'s count —
    /// exactly `knows(count:)`, a count admitted with no setup
    /// included — so the window moves no Space for it under Use or
    /// Later, only numbers (#3644 ▸ ruling 2026-12-03).
    func storesArrangement(
        _ profile: Profile,
        in order: ScreenOrder
    ) -> Bool {
        profile.knows(count: order.count)
    }

    /// The arrangement Use and Later run: at a count `profile` knows,
    /// the one the window showed (`arrangement(of:in:)`), refusing
    /// any other; else `chosen`, or that one. The window sends nil
    /// on a known count, so the refusal is a backstop for a caller
    /// that does not.
    func admittedArrangement(
        _ chosen: [SpaceID: ScreenSlotKey]?,
        of profile: Profile,
        in order: ScreenOrder
    ) throws -> [SpaceID: ScreenSlotKey] {
        guard storesArrangement(profile, in: order) else {
            return chosen ?? arrangement(of: profile, in: order)
        }
        let stored = arrangement(of: profile, in: order)
        if let chosen, chosen != stored {
            throw NewScreenSetupRefusal.arrangementStored
        }
        return stored
    }
}

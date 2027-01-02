import Foundation

/// Applying profiles and the total space→display resolution
/// (#36). The monitor-change matching that decides what to apply
/// lives in `KiwiCore+MonitorChange`.
extension KiwiCore {
    // MARK: - Applying

    /// Applies a profile to live state and retiles. `cause` has
    /// no default so every caller classifies itself (AGENTS.md
    /// §5) — `ProfileApplyCause` states what each one implies.
    /// The prune has two independent causes (`cause.prunesStale
    /// || switching`); a load starts the shown Desktops' session
    /// sizes fresh, and a switch keeps them (#2921).
    func apply(
        profile: Profile,
        cause: ProfileApplyCause
    ) {
        // Owed #1741 and #1752 crossings end at the first apply.
        profiles.arrangementInFlight += 1  // #1790: no retire mid-apply
        defer { profiles.arrangementInFlight -= 1 }
        defer { desktopMemory.installing = nil }
        if cause == .explicit { clearSessionScreenOrder() }
        adoptAppWide(from: profile)
        adoptSharedLook(from: profile)
        let pruneStaleSpaces = cause.prunesStale
        let forceRetile = cause.forcesRetile
        supersedeMonitorSettle()
        // #1230: file the OUTGOING profile's partitioning before
        // anything rebuilds the space set, and learn in one
        // answer whether this apply is a profile CHANGE — which
        // gates the prune below and the restore after it.
        let heldBefore = Set(state.heldSpaces.keys)
        let isFirst = liveHome == nil
        // A held number this profile claims moves off it first.
        reclaimHeldNames(
            declared: profile.declaredSpaces,
            into: .profile(profile.name)
        )
        let switching = recordOutgoingPartitioning(before: profile)
        // Before any incoming write moves what is live (#1790, #4530).
        let (temporaries, parted) =
            switching
            ? temporariesParted(from: profile.declaredSpaces)
            : (Set(liveTemporarySpaces), [:])
        // Its own pass draws the incoming sizes (#2921).
        desktopMemory.installing = .init(
            arrangement: .profile(profile.name),
            switching: switching
        )
        // Its splits lay out in its own numbering, fitted, as its
        // pins do; a read of the outgoing numbering comes before this.
        refitScreenOrder(for: profile, cause: cause)
        profiles.screenOrderInFlight = screenOrder(for: profile)
        defer { endScreenOrderInFlight() }
        // A held Space keeps the icon it had where it lived (#1507),
        // read before the incoming settings replace them.
        let outgoingIcons = tiler.settings.spaceIcons
        // The engine's cached durations sync via
        // `TilingEngine.settings.didSet` (#51).
        installSettings(resolvedSettings(of: profile), switching: switching)
        // A load starts the shown Desktops' sizes fresh; a switch
        // keeps them, filed under the arrangement they were made
        // under (#2921 rulings 5 and 6).
        if cause == .explicit { forgetSessionRatiosOnShownDesktops() }
        // An explicit apply ends every stack flip; an event or
        // monitor apply keeps them (#2771).
        if forceRetile { forgetStackFlips() }
        let declared = profile.declaredSpaces
        // A seed this profile declares is its own now (#1175).
        retireHealedSpaces(declared: declared)
        // Seed live order from the profile's stored list so
        // creation order matches display order. Using
        // orderedSpaces (never the declaredSpaces Set) means
        // WorkspaceManager.order follows the profile's list,
        // not Set-hash order — making the subsequent
        // buildProfile capture deterministic and faithful.
        // `ensureSpace` early-returns for spaces that already
        // exist (profile switch with shared names), so
        // reconcile the order explicitly (#75/#55).
        for id in profile.orderedSpaces {
            state.workspaces.ensureSpace(id)
        }
        orderAppliedSpaces(profile.orderedSpaces, first: isFirst)
        // A profile CHANGE always replaces the space set (#1230):
        // name-matching into the outgoing profile's Spaces is what
        // made two profiles' `1` the same Space, and merged an
        // arrangement away for good. Derived, not a third
        // classification Bool — the growth threshold above stands.
        // #1507/#1790: a switch holds what the incoming profile
        // does not name; a same-profile Load keeps temporaries.
        if switching {
            holdAndPrune(
                declared: declared,
                orderedBy: profile.orderedSpaces,
                icons: outgoingIcons.renamed(parted),
                temporaries: temporaries,
                preferring: profile.fallbackSpace
            )
        } else if pruneStaleSpaces {
            pruneSpaces(
                keeping: declared.union(state.heldSpaces.keys)
                    .union(temporaries),
                orderedBy: profile.orderedSpaces,
                preferring: profile.fallbackSpace
            )
        }
        if pruneStaleSpaces {
            // An authoritative reconcile just fixed the live space
            // set — mirror it into the sidecar so the cold-boot
            // seed can't re-inject a space this prune dropped
            // (#77). No-op when not GUI-managed. A switch-driven
            // prune deliberately does NOT sync: the sidecar is the
            // user's managed config, and a Desktop binding
            // swapping profiles under them must not rewrite it.
            syncGuiSpacesToLive()
        }
        // #1230: put this profile's windows back in its own Spaces,
        // after the prune, so what it never saw is in its fallback.
        let restored =
            switching ? restoreProfilePartitioning(of: profile) : nil
        // Dense over all live spaces: a space a (hand-edited,
        // sparse) profile doesn't declare reverts to bsp
        // instead of keeping the previous state's mode.
        // A held or temporary Space's mode is its own (#1507, #1790).
        for space in state.workspaces.allSpaces
        where state.heldSpaces[space.id] == nil
            && !(temporaries.contains(space.id)
                && !declared.contains(space.id))
        {
            setSpaceMode(
                space.id,
                profile.spaceModes[space.id] ?? .bsp,
                keepingSizes: switching
            )
        }
        // Adopt the pins of the set covering the live monitors
        // (none when the profile loads dirty on other hardware),
        // crossing the #3805 plan debt at this count first.
        let live = liveFingerprints
        let fitting = profile.set(matching: live)
        let fits = fitting != nil
        spacePins = keepingPins(
            of: temporaries.subtracting(declared),
            over: runtimePins(of: profile)
        )
        // Adopt the profile's explicit rehome target (#68);
        // a dangling reference reads as unset.
        fallbackSpace = profile.fallbackSpace.flatMap {
            declared.contains($0) ? $0 : nil
        }
        installLineups(profile.lineups ?? [])
        // After the pins, which a held Space's home pin joins; one
        // back under its own name takes this profile's mode.
        for id in refileHeldSpaces(
            declared: declared,
            into: .profile(profile.name)
        ) {
            setSpaceMode(
                id,
                profile.spaceModes[id] ?? .bsp,
                keepingSizes: switching
            )
        }
        // THIS profile's override tiers (#55, #109), passed
        // explicitly: callers adopt after apply, so
        // `currentName` may still be the old profile.
        reapplyStructuredOverrides(profile)
        // A renumbered held Space owes its ⌃⌥N (#485's top-up).
        if heldRenumbered(since: heldBefore) { topUpDigitShortcuts() }
        // A bound Desktop switch's handler activates its own Space.
        // The carry reads its own topology on purpose: this door is
        // also a no-snapshot verb path (`load_profile`), and the
        // carry is idempotent (#1145).
        finishArrangementApply(
            pass: forceRetile ? .apply : .event,
            follow: cause == .desktopSwitch ? nil : restored
        )
        // LAST, and this door's alone (#1249): everything above
        // still reads the OUTGOING name, which is why
        // `reapplyStructuredOverrides` is handed the incoming
        // profile's tiers explicitly. `fits` is the #36 verdict,
        // read off the set already matched for the pins.
        profiles.becameLive(profile, fits: fits)
        releaseHoldsOfMissingProfiles()  // #4612
        updateBars()  // #1790: the adoption moved `isTemporary`
    }

    /// Applies a composed Standard fallback (#53): transient,
    /// nothing is written until the user saves. `forceRetile`
    /// classifies the caller like `apply(profile:)`.
    func apply(
        composed: ProfileComposition.Composed,
        forceRetile: Bool
    ) {
        clearSessionScreenOrder()
        profiles.screenOrders.fitted = nil
        supersedeMonitorSettle()
        profiles.arrangementInFlight += 1  // #1790: no retire mid-apply
        defer { profiles.arrangementInFlight -= 1 }
        defer { desktopMemory.installing = nil }
        let heldBefore = Set(state.heldSpaces.keys)
        let isFirst = liveHome == nil
        let outgoingIcons = tiler.settings.spaceIcons
        reclaimHeldNames(
            declared: Set(composed.spaces),
            into: .standard(composed.sourceName)
        )
        // #1230/#1829: a Standard is an arrangement like a
        // profile — file the outgoing one, restore its own.
        let standard = HeldOrigin.Arrangement.standard(composed.sourceName)
        let switching = recordOutgoingPartitioning(before: standard)
        let (temporaries, parted) =
            switching
            ? temporariesParted(from: Set(composed.spaces))
            : (Set(liveTemporarySpaces), [:])
        desktopMemory.installing =
            .init(arrangement: standard, switching: switching)
        profiles.screenOrderInFlight = screenOrder(holding: [])
        defer { endScreenOrderInFlight() }
        // A seed the Standard plans is its own now (#1175).
        retireHealedSpaces(declared: Set(composed.spaces))
        installSettings(
            wearingSharedLook(composed.settings),
            switching: switching
        )
        // A forced Standard apply is a load (#2921 ruling 6); after
        // a reload it finds nothing left to clear.
        if forceRetile {
            forgetSessionRatiosOnShownDesktops()
            forgetStackFlips()  // #2771
        }
        for space in composed.spaces {
            state.workspaces.ensureSpace(space)
            setSpaceMode(
                space,
                composed.spaceModes[space] ?? .bsp,
                keepingSizes: switching
            )
        }
        orderAppliedSpaces(composed.spaces, first: isFirst)
        // Held while the outgoing pins still stand (#1507, #1790).
        if switching {
            holdAndPrune(
                declared: Set(composed.spaces),
                orderedBy: composed.spaces,
                icons: outgoingIcons.renamed(parted),
                temporaries: temporaries
            )
        }
        // Honor the composed layout's own plan (#485): the resolve
        // below puts an unpinned Space on main (#3805), so a composed
        // plan's Spaces would otherwise pile onto it.
        adoptComposedPlacement(
            composed,
            keepingPinsOf: temporaries.subtracting(composed.spaces)
        )
        let follow = switching ? restoreStandardPartitioning(composed) : nil
        refileHeldSpaces(
            declared: Set(composed.spaces),
            into: .standard(composed.sourceName)
        )
        fallbackSpace = nil
        installLineups([])
        // A transient Standard has no keybinding or app-rule
        // override — revert to the base gui.json config
        // (#55 phase 6, #109).
        reapplyStructuredOverrides(nil)
        if heldRenumbered(since: heldBefore) { topUpDigitShortcuts() }
        finishArrangementApply(
            pass: forceRetile ? .apply : .event,
            follow: follow
        )
        // Last, like `apply(profile:)`'s `becameLive`: the filing
        // above read the outgoing arrangement, which this stands
        // down (`ProfileSaveAdoptionTests`).
        profiles.standardIsLive(
            ActiveStandard(
                name: composed.sourceName,
                spaces: Set(composed.spaces),
                title: composed.sourceTitle
            )
        )
        releaseHoldsOfMissingProfiles()  // #4612
        updateBars()  // #1790: the adoption moved `isTemporary`
    }

    /// Re-applies the active profile (or recomposes the active
    /// Standard) after a config reload, so the Lua base state
    /// never clobbers profile-owned tiling. No-op in the plain
    /// transient state; true when it replaced the settings.
    @discardableResult
    func reapplyActiveProfileState() -> Bool {
        if let name = profiles.currentName,
            let profile = try? profiles.read(name: name)
        {
            // Explicit: reloads follow a config/profile edit
            // whose deltas may sit inside the tolerance.
            apply(profile: profile, cause: .reapply)
            return true
        } else if profiles.currentStandard != nil,
            let composed = composeMonitorChangeFallback(
                displays: state.workspaces.allDisplays
            )
        {
            // Recompose through the same baseline-aware fallback as
            // a monitor change, so a reload while on the transient
            // Starter Standard re-applies the LADDER, not the count's
            // workflow Standard (#485). `apply` adopts its placement
            // and files what it recomposed (#1509).
            apply(composed: composed, forceRetile: true)
            return true
        }
        return false
    }
}

import Foundation

/// The `.windowCreated` fold — placement and initial focus decision (§2.1).
extension StateCoordinator {
    mutating func applyWindowCreated(
        _ window: ManagedWindow,
        effects: inout AppliedEffects
    ) {
        // Forget record to test if window was minimized (#40, #673).
        // A restart keeps the place alone (#4236).
        let minimizedFrom = minimizedFrom(window.id)
        effects.appearedWasMinimized =
            forgetMinimized(window.id) || minimizedFrom != nil
        unjudgedFilings.remove(window.id)
        // Consumed on every arrival, like `arrivalDisplay`.
        let arrivedAt = arrivalStamp
        arrivalStamp = nil
        let screenChange =
            screenChangePlacements.removeValue(forKey: window.id)
        // A hide's return, consumed on every arrival (#3822).
        let owner = departedOwners.removeValue(forKey: window.id)
        effects.returnedFromHide = owner?.kind == .hidden
        // A close return is placed as NEW (#1414/#1561): memory,
        // slot and any restore filed over it dropped FIRST, so
        // every reader below sees one fact; consumed on every arrival.
        if closedDepartures.remove(window.id) != nil {
            rememberedSpaces[window.id] = nil
            restoredFrames[window.id] = nil
            retireDepartureRecord(of: window.id)
            effects.closedReturnPlacedAsNew = true
        }
        // A re-filed float has no place to return to (#4236).
        if departedSlots[window.id]?.rank == DepartedSlot.last {
            retireDepartureRecord(of: window.id)
        }
        effects.hadRememberedSpace = rememberedSpace(of: window.id) != nil
        effects.returnedToPocket = pocketPhase(of: window.id) != nil
        // Once: the restore's debt is the FIRST arrival's (#1362).
        let restored = restoredFrames.removeValue(forKey: window.id)
        effects.restoredFrame = restored?.frame
        // Back on a shown Desktop: the away ledger's entry ends
        // (#1146).
        let away = awayWindows.removeValue(forKey: window.id)
        // A live window's hand-off link means nothing (#1387):
        // read once for the departed return below, then spent on
        // every arrival, since a restore or a re-home returns a
        // window outside that branch.
        // The sizes it left with are spent there too (#4236).
        defer {
            departedSlots[window.id]?.handedTo = nil
            departedSlots[window.id]?.share = nil
            departedSlots[window.id]?.shareless = false
        }
        windows.upsert(window)
        // A pocket window's flags are the slot's (#2446).
        if pocketPhase(of: window.id) == nil, restored?.floating == true {
            floatByHand(window.id)
        }
        restoreIntents(of: window, wasAway: away?.pid == window.pid)
        // Screen wins on multi-monitor Desktop moves (#1010).
        let arrival = arrivalDisplay
        arrivalDisplay = nil
        let arrivalArea = arrivalPlacement
        arrivalPlacement = nil
        let owed = returningFocus
        returningFocus = nil
        let focus = arrivalFocus
        arrivalFocus = .foreground
        var quiet = false
        var named: SpaceID?
        if case .quiet(let into) = focus {
            quiet = true
            // A Space a profile switch retired is never re-created.
            named = into.flatMap { workspaces[$0] == nil ? nil : $0 }
        }
        let claim = pocketClaimed
        pocketClaimed = nil
        let claimed = claim == .claimed(window.id)
        // A pocketed window comes back to the slot, filed nowhere.
        if readoptPocketWindow(window.id) { return }
        let remembered = rememberedSpaces[window.id]
        var preferred = arrivalScreenHome(
            of: windows[window.id],
            remembered: remembered,
            arrival: arrival,
            area: arrivalArea
        )
        // The Space moved, not the window (#4451).
        if preferred != nil,
            let home = livingRememberedSpace(remembered),
            stoodThroughScreenChange(
                screenChange,
                home: home,
                arrival: arrival
            )
        {
            preferred = nil
            effects.keptThroughScreenChange = home
        }
        effects.rehomedToScreenSpace = preferred
        let held = preferred ?? livingRememberedSpace(remembered)
        // A popup skips the rule (#1602, #2475), and so does the
        // window a Pocket key claims (#2612 ▸ 7); a Space a quiet
        // open named stands in for the rule, through its gate (#3152).
        let popup = windows[window.id]?.isPopup ?? false
        let rule = appRuleSpace(of: window)
        let ruled =
            held == nil && !popup && !claimed ? named ?? rule : nil
        // Only the rule's own verdict may earn the launch follow
        // (#1599), and only into a Space the user is not in.
        // A Pocket key's candidate keeps its rule but follows none.
        // Nor does a lens's quiet open (#3122).
        let mayFollow = claim != .awaited(window.id) && !quiet
        let active = workspaces.activeSpace
        if mayFollow, let ruled, ruled != active {
            effects.placedByAppRule = ruled
        }
        // No late titled match for a Pocket key's candidate or a
        // quiet open, whose own arms place the window (#3341).
        noteTitledRulePending(
            window,
            arrivedAt: arrivedAt,
            ruleGateOpen: held == nil && !popup && !claimed && mayFollow,
            followed: effects.placedByAppRule != nil
        )
        // A popup the rule skipped may ride that follow (#3189).
        if mayFollow, held == nil, popup, !claimed, let rule,
            rule != active
        {
            effects.popupSkippedRule = rule
        }
        let target = held ?? ruled ?? workspaces.activeSpace
        guard let target else { return }
        if let minimizedFrom {
            effects.minimizedFrom = .init(
                space: minimizedFrom,
                desktop: owner?.desktop
            )
            rememberedSpaces[window.id] = nil
            // Its place is in that Space alone (#4236).
            if minimizedFrom != target {
                retireDepartureRecord(of: window.id)
            }
        }
        // A window opened while tiling is off joins the end (#3008).
        let tilingOff = isTilingOff(target)
        let mode = workspaces[target]?.mode ?? .bsp
        let track =
            mode == .track
            ? (trackParams.override[target]
                ?? TrackOverride())
                .resolved(onto: trackParams)
            : nil
        if remembered?.space == target,
            let slot = departedSlots[window.id]
        {
            // A return takes the slot it left, ranked against the
            // members already back (#1207) — ahead of the track
            // spawn rule, which placed it as a new window (#1387) —
            // and so does a restored filing the restart ranked
            // (#3879).
            if effects.returnedFromHide || minimizedFrom != nil {
                effects.rankPlaced = .init(
                    window: window.id,
                    space: target,
                    rank: slot.rank
                )
            }
            workspaces.add(
                window.id,
                to: target,
                rank: slot.rank,
                ranks: departedRanks,
                column: mode == .scrolling ? slot.column : nil
            )
            if mode == .track, slot.trackBreak == .head {
                workspaces.withSpace(target) {
                    $0.takeTrackBreakBack(
                        for: window.id,
                        from: slot.handedTo
                    )
                }
            }
            if let share = slot.share {
                workspaces.withSpace(target) {
                    $0.takeShareBack(share, for: window.id)
                }
            }
        } else if let track, !tilingOff, !window.isFloating {
            workspaces.add(
                window.id,
                to: target,
                trackRule: track.newWindow,
                trackPosition: track.newWindowPosition,
                spillCapacity: trackCapacities[target],
                trackCap: track.trackCap,
                isTiled: { [windows] id in
                    guard let window = windows[id] else {
                        return false
                    }
                    // Fullscreen window occupies no tiled slot (#670).
                    return !window.isFloating
                        && !window.isFullscreen
                }
            )
        } else if mode == .scrolling, !tilingOff, !window.isFloating,
            joinsFocusedColumn(in: target)
        {
            // No step places it in the stored rows: an undo step
            // naming the Space ends, as for a Track spawn (#4619).
            workspaces.add(
                window.id,
                toFocusedColumnOf: target,
                position: spawnOverride[target]
                    ?? scrollingParams.newWindowPlacement,
                isTiled: { [windows] id in
                    guard let window = windows[id] else { return false }
                    return !window.isFloating && !window.isFullscreen
                }
            )
        } else {
            let placement =
                tilingOff
                ? .last
                : spawnOverride[target] ?? spawnPlacements[mode]
                    ?? .afterFocused
            effects.spawnPlaced = .init(
                window: window.id,
                space: target,
                placement: placement,
                anchor: workspaces[target]?.focused
            )
            workspaces.add(window.id, to: target, placement: placement)
            // Floating window in own_track space gets dormant break marker
            // (#160).
            if track?.newWindow == .ownTrack {
                workspaces.withSpace(target) {
                    $0.trackBreaks.insert(window.id)
                }
            }
        }
        // A RETURNING window joins its space without stealing an
        // existing focus (#636): the re-track burst arrives in
        // arbitrary per-pid order, so the focus REPORT — never
        // re-track order — is the authority. A transient overlay
        // is granted nothing (#300/#671), asked of STATE, not the
        // snapshot (a remembered-tiled restore above may have just
        // cleared it); and it beats the `focused == nil` arm, so
        // an overlay spawning into a focusless space leaves it
        // nil — a popup is not a settle target.
        // A Desktop return's owed window takes the focus when it
        // RETURNS, and while it is still departed no other
        // returning window claims the vacancy (#1207).
        let owedHere =
            owed.map {
                $0 != window.id
                    && rememberedSpaces[$0] == .departed(target)
                    && windows[$0] == nil
            } ?? false
        // A window a lens opened quietly takes no focus (#3122).
        guard windows[window.id]?.isTransientOverlay != true, !quiet
        else { return }
        let newInFront = !effects.hadRememberedSpace && focus == .foreground
        if effects.hadRememberedSpace, owed == window.id,
            target == workspaces.activeSpace
        {
            workspaces.focus(window.id, in: target)
            effects.paidReturningFocus = true
        } else if newInFront
            || (workspaces[target]?.focused == nil && !owedHere)
        {
            // A new window — a close return among them (#1414):
            // its own report then arrives intended, and the
            // placement distrust never reads it. Only where its app
            // holds the keys, or the ring would leave them (#3152).
            // The focus it took is its restore's ask (#3024).
            if target == workspaces.activeSpace {
                effects.focusBefore = workspaces[target]?.focused
                effects.arrivedFocused = newInFront
            }
            workspaces.focus(window.id, in: target)
        }
    }

    /// The remembered Space, unless a DEPARTED window's Space no
    /// longer exists (#1230). A minimized window opens where the user
    /// is, so its memory names none (#4236).
    ///
    /// `workspaces.add` ensures its target, so a window returning
    /// from an away Desktop would silently re-create the Space it
    /// left into a profile that does not declare it — a Space
    /// switching profiles just dropped. Falling through instead
    /// lands it the ordinary way, which is what the profile's
    /// `fallback_space` is for.
    ///
    /// `.restored` is deliberately NOT gated: the session restore
    /// files a window under its Space before that Space is
    /// rebuilt (#1010), so requiring it to exist would strand
    /// every restored window in the active Space instead.
    private func livingRememberedSpace(
        _ remembered: SpaceMemory?
    ) -> SpaceID? {
        switch remembered {
        case .departed(let space)?:
            return workspaces[space] == nil ? nil : space
        case .restored(let space)?: return space
        case .minimized?, nil: return nil
        }
    }

    /// Screen home for arrivals crossing displays (#1010) — the
    /// verdict is `screenHome`'s one copy; what this adds is the
    /// arrival's own gate: a WATCHED DEPARTURE. A `.restored`
    /// memory is KiwiDesk's own filing, never an observed move —
    /// after an undock macOS piles windows onto the built-in
    /// screen, and following THAT frame would discard the very
    /// layout the snapshot exists to put back (#671). The caller's
    /// second gate is `stoodThroughScreenChange` (#4451).
    private func arrivalScreenHome(
        of window: ManagedWindow?,
        remembered: SpaceMemory?,
        arrival: DisplayID?,
        area: PlacementID?
    ) -> SpaceID? {
        guard let window,
            case .departed(let home)? = remembered
        else { return nil }
        return screenHome(
            of: window,
            leaving: home,
            landingOn: arrival,
            in: area
        )
    }
}

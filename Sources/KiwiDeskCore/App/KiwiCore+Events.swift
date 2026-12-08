import AppKit
import Foundation

/// The event flow: every `KiwiEvent` from the AX event loop
/// routes through `handle` — state first, then per-event side
/// effects, then the structural retile — plus the snapshot
/// restore that replays state after wake/unlock or a crash.
/// Split from `KiwiCore.swift` (wiring) for file size (§2).
extension KiwiCore {
    func handle(_ event: KiwiEvent) {
        tiler.meter.add(\.events)  // #1508
        // A Tile over a rule, ahead of every reader (#2975).
        guard let event = applyingTileOverRule(event) else { return }
        noteVisionMaskEvent(event)
        // `state.apply` folds the event in and hands back the
        // facts the write erases — the gone window's app / space /
        // focus, the pre-echo focus, a float flip, and the appear
        // facts (#166). handle() only composes the clock/AX-aware
        // side effects on top; the pure classifiers stay below.
        state.spawnPlacements = Dictionary(
            uniqueKeysWithValues: TilingSettings.spawnPlacementPaths.map {
                ($0.0, tiler.settings[keyPath: $0.1])
            }
        )
        state.spawnOverride = tiler.settings.placementOverride
        state.trackParams = tiler.settings.track
        // Fill-then-spill needs each track space's capacity (#437),
        // which is display geometry — resolve it here and mirror it
        // in like `trackParams`, so a `focused_track` spawn reads a
        // plain Int and the state core stays geometry-free. Only a
        // window creation consumes it, so skip the per-space context
        // builds on every other (higher-frequency) event.
        if case .windowCreated(let window) = event {
            state.trackCapacities = tiler.trackCapacities(state: state)
            // The screen the arriving window physically sits on
            // (#1010, #3052), mirrored in like the capacities
            // above: the fold prefers the space THAT display
            // shows over the one the window remembered on
            // another screen, and resolving a frame to a screen
            // needs `NSScreen` plus the AX/AppKit y-flip —
            // neither of which the pure state core may read
            // (§2.6). `screen(containing:)` owns the flip.
            let arrival = arrivalFrame(of: window)
            state.arrivalDisplay =
                TilingEngine.screen(containing: arrival)?.kiwiDisplayID
            state.arrivalPlacement = areaPlacement(holding: arrival)
            // The Desktop return's owed focus, mirrored (#1207).
            state.returningFocus = desktopMemory.returnFocus.owed()
            // How it may take the focus (#3122, #3152), likewise.
            state.arrivalFocus = arrivalFocus(of: window)
            claimCrossSessionArrival(window)  // #1385
        }
        // Read BEFORE the fold below overwrites or removes them.
        let undoFold = layoutUndoFold(for: event)  // #3601
        let preEventFrame = preEventFrame(of: event)
        let goneWindowPID = goneWindowPID(of: event)
        let priorDisplayCount = state.workspaces.allDisplays.count
        let prior = settlingReading(for: event)
        if case .appLaunched(let pid, _, let bundleID) = event {
            otherWindowManagers.noteLaunch(pid: pid, bundleID: bundleID)
        }
        if case .appTerminated(let pid) = event {
            otherWindowManagers.noteExit(pid: pid)
            prepareAppExit(pid)
        }
        let detectedFlip = detectedFlip(event)
        let provenance = arrivalProvenance(of: event)  // #2630
        let pocketClaim = claimPocketArrival(event, provenance: provenance)
        state.pocketClaimed = pocketClaim  // #2612
        // A late titled match's gate (#3341).
        let watched = provenance?.watchedCreate == true
        state.arrivalStamp = watched ? wallClock() : nil
        let anchorBeforeFold =
            event.goneWindowID == nil ? nil : focusedWindowID  // #2888
        let effects = state.apply(event)
        var newlyCreatedWindow: WindowID? = nil
        var launchFollow: (WindowID, LaunchFollowIntent.Claim)? = nil
        var sentAway = false
        var arrivalArm: (() -> Void)? = nil  // #3024
        var goneReason: WindowGoneReason? = nil
        // A settled monitor change takes its own one retile (#1612).
        var settleRetiles = false
        switch event {
        case .displaysChanged:
            tiler.displaysChanged()
            borders.displaysChanged()
            // A screen back may show another Space than filed.
            desktopMemory.shownUserSpaces = [:]
            drainHeldScreenCalls()  // #3631: resolve inputs first
            if monitorChangeSettles(priorCount: priorDisplayCount) {
                if !monitorSettlePending { noteSettling(prior) }
                scheduleMonitorSettle()
                settleRetiles = true
                // Owed: windows wait for the profile, bars re-home.
                if monitorSettlePending { updateBars() }
            } else {
                handleScreenChange(announcing: priorDisplayCount == 0)
                emitMonitorChange()
            }
        case .windowFocused(let id):
            handleWindowFocused(id, effects: effects)
        case .windowCreated(let window):
            // A brand-new window supersedes a pending follow
            // of a hidden window (see above).
            deferred.cancel(.focusFollow)
            newlyCreatedWindow = window.id
            // A flapped window's parked size bounds come back
            // BEFORE the arrival retile below (#1049), so the
            // re-add tiles straight to the learned answer
            // instead of re-running the whole dance.
            tiler.reviveSizeBound(window.id, pid: window.pid)
            if effects.closedReturnPlacedAsNew {
                onLog(
                    "close return: w\(window.id.raw) re-shown — "
                        + "placed as new, focus "
                        + (focusedWindowID == window.id ? "taken" : "left")
                        + " (#1414/#1561)"
                )
            }
            guard let provenance else {
                assertionFailure("an arrival's provenance is read first")
                break
            }
            // The Pocket key's window, ahead of its event (#2612).
            if pocketClaim == .claimed(window.id) {
                takePocketClaim(window.id, retiling: false)
            }
            announceArrival(
                window,
                provenance: provenance,
                effects: effects
            )
            // #1010: narrate the cross-screen arrival, which a
            // device trace cannot read off the membership.
            if let rehomed = effects.rehomedToScreenSpace {
                onLog(
                    "arrival: w\(window.id.raw) came back on "
                        + "another screen — homed to space "
                        + "\(rehomed.raw)"
                )
            }
            // #1007: a follow sent this window to a Desktop
            // nobody was showing, and THIS is when it becomes
            // addressable again. After the re-home above, so the
            // space it activates is the one the arrival settled
            // on. A no-op unless this window is the one owed.
            payFollowedFocus(arrived: window.id)
            // #1207: the Desktop return's owed focus, paid where
            // the fold said it returned.
            payReturningFocus(arrived: window.id, effects: effects)
            // #1875: Move here's focus, a plain one, into the Space
            // the window was moved into.
            payMoveHereFocus(arrived: window.id)
            // #1599: a launch follows its window into the Space
            // its app rule chose — claimed here, switched after
            // the arrival retile below has filed the window.
            launchFollow = claimLaunchFollow(
                arrived: window,
                provenance: provenance,
                effects: effects
            ).map { (window.id, $0) }
            sentAway = moveQuietArrival(window, provenance: provenance)
            arrivalArm = arrivalScrollArm(window.id, effects: effects)
            // #1362: the snapshot frame the restore could not set
            // on an untracked window, seeded before the arrival
            // retile below delivers it.
            payRestoredFrame(arrived: window.id, effects: effects)
        case .windowMoved(let id, let frame):
            handleFloatGeometryForBars(id)
            // Keep the ring glued to a window being moved. `follow`
            // self-suppresses when the WindowServer stream already
            // tracks the ring (#285) and while our own animation
            // drives the window (#594), so a laggy AX echo can't
            // rewind it — the guards live there, once. No size
            // pin: an echo IS reality (#677).
            borders.follow(
                id,
                windowFrame: frame,
                source: .axEcho,
                pin: nil
            )
            followMarks(
                id,
                windowFrame: frame,
                source: .axEcho,
                pin: nil
            )
            // A genuine user move (not the echo of our own
            // frame-set) supersedes a pending stash restore:
            // the user took the window over, so the captured
            // frame no longer says where it belongs (#412).
            // A frame AT a stash corner is treated as an echo
            // even past the applier's grace — a stalled app's
            // late stash echo must not strand the window there.
            if !tiler.didRecentlySetFrame(id),
                !tiler.looksStashed(frame)
            {
                tiler.forgetStash(id)
            }
            // #677: a refused SIZE emits no resized event —
            // the size never changed — but the probe's
            // position sets still echo as moves, and a move
            // echo carries the full frame: observe it. No
            // forget half here — a genuine move says nothing
            // about size bounds.
            if tiler.askEchoLikely(id) {
                observeSizeAnswer(
                    id,
                    size: frame.size,
                    channel: .moveEcho
                )
                // Reality reported — state beats stamp (#881).
                tiler.clearInstantTarget(id)
            }
            // A modifier grab feeds its own writes (#2447).
            guard !modifierGrabTakesEcho(of: id) else { break }
            let late = isLateFlick(id, frame: frame, previous: preEventFrame)
            drag.windowMoved(
                id,
                frame: frame,
                validated: late,
                late: late,
                answersPress: isHeldFlick(
                    id,
                    frame: frame,
                    previous: preEventFrame
                ),
                previous: preEventFrame
            )
        case .windowResized(let id, let frame):
            handleWindowResized(id, frame: frame, previous: preEventFrame)
            handleFloatGeometryForBars(id)
        case .windowDestroyed(let id, let wasMinimized):
            forgetGoneWindow(id, pid: goneWindowPID)
            // Classified on the compositor's word, a follow's own
            // departure excepted, and an away window joins the
            // ledger (#1146, #3052).
            goneReason = handleWindowGone(
                id,
                wasMinimized: wasMinimized,
                effects: effects
            )
        case .windowHidden(let id):
            // Same forgetting as a destroy — the id can be
            // reused whether the window closed or its app hid.
            forgetGoneWindow(id, pid: goneWindowPID)
            crash.noteDeparture(closed: false)  // #1385
            // `.hidden` rather than the timing classifier: a
            // hide is explicit, like a minimize, so there is
            // nothing to infer from how long ago the desktop
            // switched (#913).
            emitWindowDestroyed(
                id,
                app: effects.removedWindow?.app,
                bundleID: effects.removedWindow?.bundleID,
                space: effects.removedWindow?.space,
                reason: .hidden
            )
        case .windowTitleChanged(let id, _):
            noteVisionTitleChanged(id)
            // A late titled filing retiles, which rebuilds the bars.
            let filed = effects.lateTitledRule.map(payLateTitledRule)
            if filed == true {
                break
            }
            if effects.floatFlipped {
                retile()
            } else {
                // The bars draw titles, so this is a render
                // input — but only a render one. Skipped when
                // the float flip already retiled: that pass
                // rebuilds the bars itself.
                handleTitleChangedForBars(id)
            }
        case .windowOverlayChanged:
            // The fold set the flag; the `shouldRetile` pass
            // redraws the ring and the bar rows it gates (#2173).
            break
        case .windowSubroleChanged:
            // Whether the window may present changed (#1788); the
            // `shouldRetile` pass re-fits it and redraws the bars,
            // the ring and the marks.
            break
        case .windowFullscreenChanged:
            // The state fold already flipped the snapshot flag;
            // the generic `shouldRetile` retile re-partitions
            // the layout around it (#670: entering fullscreen
            // exempts the slot, leaving re-places it) and that
            // retile refreshes the bars and the ring (fills the
            // display, so a ring would show only at the
            // corners — drop it now, restore on exit).
            break
        case .desktopChanged:
            // A list a click held open names the Desktop left
            // (#2563).
            shelves.peek.dismissHeld()
            closeKeySequence()  // so does a key sequence (#1871)
            handleDesktopChange()
        case .windowRekeyed(let old, let new):
            // The whole id-retarget lives in
            // `KiwiCore+RekeyEvent.swift` (#308).
            handleWindowRekeyed(old: old, new: new)
        default:
            break
        }
        let willRetile =
            TilingEngine.shouldRetile(after: event)
            && !defersEventRetiles && !settleRetiles
        // A paid launch follow's switch retile places the arrival
        // in its Space, so the event retile would only park it.
        let followed = launchFollow.map {
            payLaunchFollow($0.0, into: $0.1)
        }
        if willRetile, followed != true, !sentAway {
            // A Desktop switch's re-sync takes one pass at its end.
            if !foldIntoSwitchResync() {
                // The user's own close or open runs now (#2187).
                withAppActMotion(
                    event,
                    effects: effects,
                    reason: goneReason
                ) {
                    retile(newlyCreatedWindow: newlyCreatedWindow)
                }
            }
            arrivalArm?()
        } else if crossedScreenCover(event, before: preEventFrame) {
            // Every reader of the verdict, since no retile runs
            // (#1787, #1788) — and the subrole re-read, since a
            // window may drop its title bar as it covers.
            if case .windowResized(let id, _) = event {
                eventLoop.reconcileForCoverCrossing(of: id)
            } else if case .windowMoved(let id, _) = event {
                eventLoop.reconcileForCoverCrossing(of: id)
            }
            updateBars()
            updateBorders()
            updateMarks()
        }
        settleDetectedFlip(detectedFlip)
        runCloseReturnTail(
            event: event,
            effects: effects,
            goneReason: goneReason,
            anchorBeforeFold: anchorBeforeFold,
            willRetile: willRetile
        )
        rebaseLayoutUndo(undoFold, effects: effects, gone: goneReason)
    }
}

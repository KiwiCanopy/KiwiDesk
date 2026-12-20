import Foundation

/// The close-return tail of `handle(_:)` (#913/#929/#935/#936,
/// #1345): whether a removal that lost the focus raises the fold's
/// successor pick, and the track restore that rides the same
/// answer. Split from `KiwiCore+Events.swift` at the §2.1 ceiling;
/// `CloseReturnStandDownWiringTests` scans THIS file.
extension KiwiCore {
    func runCloseReturnTail(
        event: KiwiEvent,
        effects foldEffects: AppliedEffects,
        goneReason: WindowGoneReason?,
        anchorBeforeFold: WindowID?,
        willRetile: Bool
    ) {
        // A close the distrust delayed past a same-app focus on
        // another Space is re-filed as the focus loss it was, owed
        // in its own Space (#2002); every other removal passes
        // through unchanged.
        let facts = healDelayedClose(
            event,
            reason: goneReason,
            effects: foldEffects
        )
        let effects = facts.effects
        let owedSpace = facts.owedSpace
        // Closing or minimizing the focused window hands focus
        // to the space's fallback (state picked one; this raise
        // makes it real). A fallback on a Desktop nobody shows is
        // refused by `focusWindow`'s own gate (#1345).
        // `closeReturnRaiseStandsDown` owns every arm that stands
        // the raise down and its argument. The fold's focus pick
        // still stands: state names the survivor, and the OS's
        // own activation reports it. Guarded on the focus loss
        // so only a removal that would raise pays the seam's
        // NSApplication read.
        let movedWithoutFocus = movedWithoutFocus(
            event,
            reason: goneReason,
            anchorBeforeFold: anchorBeforeFold
        )
        let departedWithDesktop =
            departedWithDesktop(event, reason: goneReason)
        if departedWithDesktop, let id = event.goneWindowID {
            fileSwitchDeparture(id)
        }
        let closeReturnRaiseStandsDown =
            effects.removedWindow?.focusLost == true
            && eventLoop.closeReturnRaiseStandsDown(
                after: event,
                departedWithDesktop: departedWithDesktop,
                movedWithoutFocus: movedWithoutFocus
            )
        if effects.removedWindow?.focusLost == true,
            !closeReturnRaiseStandsDown,
            let next = closeReturnPick(owed: owedSpace),
            // Belt to the fold's re-pick (#670): never raise a
            // fullscreen fallback — it would switch the user
            // to its Space on a plain window close.
            state.windows[next]?.isFullscreen != true
        {
            if owedSpace == nil, quitsNow(state.windows[next]?.pid) {
                // The active Space's focus, quitting too: its own
                // close loses the focus and hands it on (#4002).
                onLog("close-return: w\(next.raw) is quitting too")
            } else {
                raiseCloseReturn(next, facts: facts)
            }
        } else if effects.removedWindow?.focusLost == true,
            !closeReturnRaiseStandsDown
        {
            // Nothing to raise: macOS picks (#3932).
            noteEmptiedSpace(closing: effects.removedWindow?.pid)
        }
        // A structural change in a track space (spawn, close) can
        // push a window into an overflow cascade; fix the pile's
        // z-order once it settles (#193, self-gated on track +
        // actual overflow). AFTER the focus fallback above, so the
        // restore's closing re-focus targets the settled focus,
        // never a stale/nil one (which would clear focus on a
        // minimize). A removal whose return raise stood down
        // arms no restore either (#936): the drain ends in a
        // focus re-raise of the very anchor the stand-down
        // refused — the next mutation's arm heals the pile.
        if willRetile, !closeReturnRaiseStandsDown {
            afterSwitchResync { [self] in
                scheduleTrackZOrderRestoreIfOverflowing()
            }
        }
        // #951/#952 diagnosis: narrate the decision above. AFTER
        // the arms on purpose — the needle windows in
        // `CloseReturnStandDownWiringTests` span the definition
        // and both consulting sites.
        logCloseReturnDecision(
            event: event,
            effects: effects,
            departed: departedWithDesktop,
            movedWithoutFocus: movedWithoutFocus,
            standsDown: closeReturnRaiseStandsDown
        )
    }

    /// The window a lost focus goes to. A maximized one takes it, a
    /// traveler included, which no `Space.focused` can name (#3035),
    /// unless it is quitting: its close then reports no focus loss to
    /// hand on (#4002). An owed Space is returned to whoever holds its
    /// focus, since a quitting holder hands it on from there (#2002).
    private func closeReturnPick(owed: SpaceID?) -> WindowID? {
        if let owed { return state.workspaces[owed]?.focused }
        if let maximized = activeSpace.flatMap(state.maximizedWindow(of:)),
            !quitsNow(state.windows[maximized]?.pid)
        {
            return maximized
        }
        return activeSpace?.focused
    }

    private func raiseCloseReturn(_ next: WindowID, facts: CloseReturnFacts) {
        onLog("close-return: raising w\(next.raw)")
        let removedSlot = facts.effects.removedWindow?.tiledSlot
        // Inside a switch's re-sync the raise and its restack wait
        // for the one pass that places the row.
        afterSwitchResync { [self] in
            // The owed return's switch, on the raise's branch alone,
            // takes the one follow-shaped switch: its retile places
            // the Space and lifts its floats (#11, #412, #2002).
            if let owedSpace = facts.owedSpace {
                takeBack(facts.ownSwitch)
                followSwitch(to: owedSpace, focusing: next, byUser: false)
            } else {
                focusWindow(next, warp: true)
            }
            armCloseReturnRestack(to: next, fromRemovedSlot: removedSlot)
        }
    }
}

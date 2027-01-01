import CoreGraphics

extension TilingEngine {
    /// One window's turn in `retile`'s layout loop: skip a frame
    /// the window already holds or was already sent, else issue
    /// it and record the ask. The layout loop is its one caller,
    /// since only the layout loop records asks (#1694,
    /// `LayoutAskSeamTests`). `reissues` is whether THIS window's frame
    /// goes out past both skips; the probes stay `pass`'s own.
    func issueLayoutFrame(
        _ id: WindowID,
        target: CGRect,
        state: StateCoordinator,
        pass: RetilePass,
        reissues: Bool,
        animated: Bool,
        isNew: Bool,
        sizing promised: BatchSizing,
        latestWins: Bool
    ) {
        // The fingers hold it (#4515); the lift places it.
        guard let current = state.windows[id]?.frame,
            !animation.isHeld(window: id)
        else { return }
        // #677: the settled, echo-quiet state frame is the
        // app's answer to the engine's last ask — the gate
        // and its argument live on `observeAppAnswer`. Its
        // verdict doubles as the baseline trust for the ask
        // recorded below.
        let settledNow = observeAppAnswer(
            for: id,
            current: current
        )
        // #1439: a due corroboration probe stands in for
        // an ask the anchor already answers and is meant
        // to be issued, so neither skip below applies. A
        // forced pass keeps its own ask (#1055), and only an
        // ordinary pass carries an issue already out (#2758).
        // A window held under its plate is never resized (#3808).
        var probe =
            pass.probes || isPlateHeld(id)
            ? nil
            : takeCorroborationProbe(
                id,
                current: current,
                target: target,
                keepsIssueOut: !pass.reissues
            )
        // #2758: the question already out, for the layout frame it
        // was served for, is not asked again; its settled answer
        // places the frame. A moved frame re-asks it there, keeping
        // the ask's baseline.
        if let carried = probe, carried.sameQuestion {
            if carried.alreadyOut {
                meter.add(\.framesSkipped)
                return
            }
            probe?.baseline = boundLearner.lastAsks[id]?.settledFrom
        }
        // Tolerance: apps clamp what we set (character
        // grids, minimum sizes), so the reported frame is
        // often a hair off the target. Re-applying an
        // unchanged target just wobbles the window. #677:
        // a target the app has twice refused is "already
        // there" too — re-issuing it restarts an
        // animation the window can never perform, forever.
        // An unanswered instant set outranks the stale state
        // frame: no re-ask, no slide from the corner (#1912).
        let sent = commandedFrame(of: id)
        // A window already at its park — lifted as macOS lifts a
        // parked window — is there, on a re-issuing pass too: only
        // a departure the stash owes forces a park. The stash's
        // rule: an unanswered ask that left the corner outranks
        // the state frame, here and in the tolerance skip below
        // (#1508, #1912, #2235).
        let parks = looksStashed(target)
        // On a switch that leaves this window to the tolerance, state
        // and ask must both read the target: a stale state frame hides
        // an ask sent elsewhere, and the ask one the app dropped.
        let sentElsewhere =
            pass.reissues && sent.map { !Self.close($0, to: target) } == true
        let unanswered =
            pass.reissues && !Self.close(current, to: target)
        let leftThePark =
            parks && sent.map { !Self.parked($0, at: target) } == true
        if probe == nil, parks, !leftThePark,
            Self.parked(current, at: target)
        {
            animation.cancel(window: id)
            meter.add(\.framesSkipped)
            return
        }
        if probe == nil, !reissues, !unanswered, let sent,
            animation.targetFrame(window: id) == nil,
            Self.close(sent, to: target)
        {
            meter.add(\.framesSkipped)
            return
        }
        // A window its spring still draws elsewhere has not arrived,
        // however old its app's last report is (#4515).
        let away =
            animation.drawnFrame(window: id).map {
                !Self.close($0, to: target)
            } ?? false
        if probe == nil, !reissues, !leftThePark, !away,
            !sentElsewhere,
            Self.close(current, to: target)
                || sizeBoundExplains(
                    id,
                    current: current,
                    target: target
                )
        {
            animation.cancel(window: id)
            meter.add(\.framesSkipped)
            return
        }
        meter.add(\.framesIssued)
        let issued = probe?.frame ?? target
        let from = sent ?? current
        // The window changing state (#2676) follows its own switch
        // and springs its size.
        let changing = stateChangeWindows.contains(id)
        // A re-send of a user's ask stays theirs (#3809), save on
        // an explicit apply, an own ask; read before `applyFrame`
        // retires it.
        let byUser =
            userResizedWindows.contains(id)
            || !pass.probes
                && boundLearner.lastAsks[id].map {
                    $0.byUser && Self.sameSize($0.size, issued.size)
                } == true
        let instant = applyFrame(
            id,
            from: from,
            to: issued,
            animated: (changing
                ? settings.animations.onStateChange : animated)
                && !Self.parkSnaps(from: from, to: issued) {
                    looksStashed($0)
                },
            isNewWindow: isNew,
            sizing: changing && stateChangeSprings
                ? .allSpringSized : promised,
            latestWins: latestWins
        )
        boundLearner.recordAsk(
            id,
            size: issued.size,
            settledFrom: settledNow
                ? current.size : probe?.baseline,
            byUser: byUser,
            endsInBand: applier.edgeBand(issued, setSize: true) != nil
        )
        if Self.instantAskOwesProbe(
            pass: pass,
            switching: motionGate.isSwitching,
            wroteInstantly: instant
        ) {
            onInstantLayoutAsk(id)
        }
    }

    /// Whether the overlays follow `id`'s window rather than lead
    /// its commanded frame (#3809): its live ask is the layout's
    /// last, and no user's resize made it.
    func followsWindow(_ id: WindowID) -> Bool {
        guard let commanded = commandedFrame(of: id)?.size,
            let ask = boundLearner.lastAsks[id], !ask.byUser
        else { return false }
        return Self.sameSize(ask.size, commanded)
    }

    /// Two sizes as one ask: within a point per axis, which only
    /// absorbs float noise on an issued size.
    static func sameSize(_ a: CGSize, _ b: CGSize) -> Bool {
        abs(a.width - b.width) <= 1 && abs(a.height - b.height) <= 1
    }

    /// Whether a layout frame parks or unparks a window — a corner
    /// at either end — which snaps on an animated pass too: a park
    /// is a hide, never a corner flight (#881; #2235 ruling,
    /// 2026-10-22).
    static func parkSnaps(
        from: CGRect,
        to: CGRect,
        _ looksStashed: (CGRect) -> Bool
    ) -> Bool {
        looksStashed(from) || looksStashed(to)
    }

    /// Whether a layout ask owes the #677 settle probe itself: an
    /// instant write never settles, so no animation schedules it
    /// (#2187). `wroteInstantly` is `applyFrame`'s own verdict. A
    /// re-issuing pass or a watched switch's owes none — a switch
    /// would read every window it shows. An edge-band ask's off-ask
    /// echo owes its own on any pass (#4224).
    static func instantAskOwesProbe(
        pass: RetilePass,
        switching: Bool,
        wroteInstantly: Bool
    ) -> Bool {
        wroteInstantly && !pass.reissues && !switching
    }
}

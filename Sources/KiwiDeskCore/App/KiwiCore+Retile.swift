import CoreGraphics

/// The one place a layout pass is driven from (`KiwiCore.retile`).
/// Everything a reflow must keep in step — the persisted scroll
/// offset, both bars, both overlay families, the float clamp —
/// runs here in a fixed order, so a new caller cannot forget half
/// of it. Split out of `KiwiCore.swift` to keep that file under
/// the size ceiling.
extension KiwiCore {
    /// `animated: nil` (the default for a bare `retile()`) means
    /// "a structural reflow" — window open/close, mode / gap /
    /// param change — and obeys `animations.on_relayout`. Callers
    /// that own a more specific trigger (space switch, swap,
    /// resize, focus slide) pass an explicit `animated:` and are
    /// gated by their own toggle instead.
    ///
    /// `sizing: .allSpringSized` promises that every window this
    /// pass touches is spring-sized (#593), which lets a shrinking
    /// pane slide its shared edge instead of snapping. Opt-in and
    /// allow-listed — `BatchSizingRoutingTests` names every call
    /// site that may promise, and `BatchSizing` argues why
    /// guessing is the one mistake that reintroduces #45.
    ///
    /// `stateChange` names the window changing state (#2676): it
    /// alone follows `animations.on_state_change` and springs its
    /// size, the rest of the pass keeping `animated` and `sizing`.
    ///
    /// `pass` is the caller's classification of the pass (#1488):
    /// `.apply` for an explicit `set_*` apply (§5), `.spaceSwitch`
    /// and `.reissue` for a switch that must re-issue frames the
    /// lagging echoes still report in place, `.event` for everything else —
    /// `RetilePass` owns why the two halves are spelled apart.
    ///
    /// `latestWins` (#3997) merges the pass's instant layout writes
    /// into one waiting set per window, as a grab's (#3266).
    public func retile(
        animated: Bool? = nil,
        pass: RetilePass = .event,
        newlyCreatedWindow: WindowID? = nil,
        sizing: BatchSizing = .mayInstantSize,
        stateChange: Set<WindowID> = [],
        userResized: Set<WindowID> = [],
        latestWins: Bool = false
    ) {
        // One pass, one read of each screen's usable area.
        let closeAreas = GeometryUtils.keepUsableAreas()
        defer { closeAreas() }
        // After the pass, held or run, the layouts it shows (#3989).
        defer {
            settleLayouts()
            onRetile()
        }
        // A held Space retires the moment it empties (#1507) —
        // every membership change retiles, so this is its one
        // choke point too, ahead of anything that lays it out.
        // A temporary one the same way, once armed (#1790).
        // A plate slide another activation took past (#1956).
        endSpaceSlideIfOvertaken()
        noteSpaceVisits()  // #1655: a Space shown without an event
        settleLineup()  // #3821: likewise a lineup
        let heldRetired = retireEmptiedHeldSpaces()
        var spacesChanged = false
        let spaceRetired = retireEmptiedTemporarySpaces() || heldRetired
        // A Space some door created by an undeclared id takes its
        // screen here, every other placement left (#1994).
        if placeUnplacedSpaces() { spacesChanged = true }
        if spaceRetired {
            // A retire owes the heal alone, never a re-resolve of a
            // hand-moved Space (#3578).
            resolveSpaceDisplays(of: [])
            spacesChanged = true
        }
        if spacesChanged { emitSpaceChange() }
        payOwedShortcutDrops()  // #1827
        // A retire here names what it changed, a follow's two (#3063).
        refillVision(retiling: false)  // #3064
        let retired = retireEndedFills()  // #2448
        fitOpenedPlates()  // #3822, ahead of the motion it arms
        armPlateMotion()  // #3808
        let owesRestack = endRowPanIfRowChanged()  // #4515
        defer { if owesRestack { scheduleZOrderRestore() } }
        // Ambient motion waits for the hand to rest (#804): the pass
        // is owed and re-run then; state, bars and rings move now.
        let asked = MotionGate.Owed(
            animated: animated,
            pass: pass,
            newlyCreatedWindow: newlyCreatedWindow,
            sizing: sizing,
            stateChange: stateChange.union(retired),
            userResized: userResized,
            latestWins: latestWins
        )
        let paying = tiler.motionGate.owed != nil
        guard let run = tiler.motionGate.admit(asked) else {
            tiler.meter.add(\.passesHeld)
            tiler.recordMonocleShown(state: state)  // #4001
            updateBars()
            updateBorders()
            updateStickyMarks()
            return
        }
        if paying { tiler.meter.add(\.passesMerged) }
        let animated = run.animated
        let pass = run.pass
        let newlyCreatedWindow = run.newlyCreatedWindow
        let sizing = run.sizing
        let stateChange = run.stateChange
        let userResized = run.userResized
        let latestWins = run.latestWins
        // The whole main-actor cost of a pass that runs, bars and
        // rings included, filed under the caller's own pass (#1508).
        let finish = tiler.meter.beginRetile(asked.pass)
        defer { finish() }
        // A z-order restore that waited for the debt rides this
        // pass's settle, or runs now when nothing animates.
        defer {
            if paying, tiler.animation.activeCount == 0 {
                tiledPlaneCameToRest(restore: true, focusRaise: false)
            }
        }
        // Session weights are validated at WRITE time against
        // the membership at press time; a membership or span
        // change afterwards can leave them infeasible, and the
        // layouts answer that by piling the whole group (#944).
        // Heal them here, before the pass renders — every such
        // change already retiles, so this is the one choke
        // point and needs no per-site arming.
        // The heal and the render read one forced-pass verdict
        // (#1055/#1355): a pre-render consumer of `layoutInput`
        // that probes past bounds joins this scope.
        tiler.withForcedPass(pass.probes) {
            healTrackSessionWeights()
        }
        // A space entering floating mode inherits the previous
        // layout's frames (#1177): seed the out-of-bounds members
        // a gather target, ahead of the strand net so a corner
        // pile takes the grid rather than one centre.
        gatherIntoFloating()
        // A float whose capture was lost while parked has
        // nothing to place it (#1352): seed a centred one here
        // so the pass's own restore delivers it — one delivery
        // path, and the stash refuses the corner meanwhile.
        recoverStrandedFloats()
        // Owed direct writes, ahead of the layout so the pass's own
        // parks cannot forget them (#2627).
        payOwedWrites()
        tiler.retile(
            state: state,
            animated: animated
                ?? tiler.settings.animations.onRelayout,
            pass: pass,
            newlyCreatedWindow: newlyCreatedWindow,
            sizing: sizing,
            stateChange: stateChange,
            userResized: userResized,
            latestWins: latestWins
        )
        // A retile-channel observation confirmed a bound
        // mid-pass (#677): the pass computed its frames BEFORE
        // believing it, so run the placement now rather than
        // leaving the residue for the next unrelated event.
        // Two at most (#1439): the first can confirm the probe it
        // issued, a third re-observes and is no edge. Drain the
        // flag or the next unrelated retile pays a placement.
        var placements = 0
        while placements < 2, tiler.takePendingBoundPlacement() {
            placements += 1
            onLog(
                "size bound confirmed during retile; "
                    + "placing residue"
            )
            tiler.retile(
                state: state,
                animated: animated
                    ?? tiler.settings.animations.onRelayout,
                pass: .event,
                sizing: sizing,
                stateChange: stateChange,
                userResized: userResized,
                latestWins: latestWins
            )
        }
        _ = tiler.takePendingBoundPlacement()
        // The heal stood down on an apply's probe (#2785).
        if pass.probes { oweApplySettlePass() }
        // An ended float Maximize gets its frame back here (#3036).
        payMaximizedFloatReturns()
        // The window changing state hides its ring until it lands,
        // a held pass's included (#2676).
        holdRingForStateChange(stateChange)
        narrateCorroborationProbes()
        // The plates follow the pass (#3808).
        updateCellPlates(
            animated: animated ?? tiler.settings.animations.onRelayout
        )
        // Scrolling reads back its own last rest (#66); other
        // modes never write `scrollRest`, so this is a no-op
        // for them.
        persistScrollRest()
        persistRunHeads()
        repaintBarsAndFloatNet(
            animated: animated ?? tiler.settings.animations.onRelayout
        ) {
            updateRingsAndMarks()
        }
    }

    /// The bars, then every step that reads the strips they paint
    /// (`shownStrips`, through `reservedStrips`) — the one tail a
    /// retile and a pass-less repaint (#1524, #4327) share, so a new
    /// strip reader joins here. `between` runs after the bars and
    /// before the readers.
    func repaintBarsAndFloatNet(
        animated: Bool,
        between: () -> Void = {}
    ) {
        updateBars()
        between()
        // Floats sit outside the layout loop, so a bar just
        // switched on (or a window just turned floating) can leave
        // one hidden under a top strip; correct it here. Must run
        // after `updateBars()`: the clamp reads the strips it
        // just painted (#242).
        clampFloatsClearOfBars()
        // A tiled sticky traveler on a floating-mode space of
        // another display gets no frame from the layout (#1217).
        rehomeFloatingTravelers(animated: animated)
    }

    /// Rings and sticky marks at the bars' freshness.
    func updateRingsAndMarks() {
        // Rings ride the same freshness as the bar: every
        // structural / focus / mode / settings retile. Runs after
        // the layout above so it reads the just-updated state
        // frames (steady state); per-tick moves come from the
        // animation tee (`tiler.onFrameApplied`).
        updateBorders()
        // The sticky marks ride the same freshness (#414); the
        // overflow marks synced with the bars above.
        updateStickyMarks()
        // An animated relayout (spawn, close, mode/gap change)
        // restacks windows, so WindowServer fires the same
        // hide/reorder events as a drag-swap — which can leave a
        // ring hidden with no matching unhide. Re-assert the full
        // ring set while the motion is under way (keyed, so a
        // burst of retiles collapses to one). Only when something
        // animates: a static retile moves nothing, so no restack,
        // no drop. The geometry half of the heal is separate and
        // lands after the motion stops (`scheduleBorderResync`,
        // #596) — this pass is visibility only, and cannot move an
        // animating window's ring.
        if tiler.animation.activeCount > 0 {
            scheduleBorderDropReconcile()
        }
    }
}

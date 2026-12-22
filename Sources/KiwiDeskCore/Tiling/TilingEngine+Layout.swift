import AppKit
import CoreGraphics

// MARK: - Layout inputs & per-display placement

/// One Space's layout input: the Space as it is placed, its tiled
/// members and the context its layout reads (#4017).
typealias LayoutInput = (
    space: Space, tiled: [WindowID], context: LayoutContext
)

extension TilingEngine {
    /// The FOCUSED display's active-space layout inputs, the one
    /// source the focused-space consumers (`persistScrollRest`,
    /// ZOrder, TrackSwap) read so the frames applied and the offset
    /// stored never drift; laid out on that Space's own display,
    /// else the main screen. `nil` without an active space or a screen.
    func layoutInput(
        state: StateCoordinator
    ) -> LayoutInput? {
        guard
            let spaceID = state.workspaces.activeSpace,
            let space = state.workspaces[spaceID],
            let screen = Self.screen(for: spaceID, in: state)
        else { return nil }
        return layoutInput(state: state, space: space, screen: screen)
    }

    /// Layout inputs for one `space` laid out on one `screen` —
    /// the shared core behind the focused `layoutInput` and the
    /// per-display retile loop. Pure over the passed screen, so a
    /// secondary display's space lays out against its own bounds.
    /// `settings` is a what-if read's (the look picker's card,
    /// #3719); nil reads the live ones.
    func layoutInput(
        state: StateCoordinator,
        space: Space,
        screen: NSScreen,
        settings: TilingSettings? = nil
    ) -> LayoutInput {
        let settings = settings ?? self.settings
        // A Space with tiling off lays out as Floating (#3008).
        var space = space
        space.mode = state.placementMode(of: space)
        // The shelf's reservation (#293, #1517) comes off the
        // visible frame before any layout sees its bounds.
        // Parking stays physical (#3517 ruling 6): `visible` is the
        // whole screen, `region` the Space's area of it.
        let visible = visibleBounds(screen)
        let region = visibleBounds(screen, for: space.id)
        // A full Monocle follow takes #2976's transform (#3063 ▸ 4).
        let follows = state.monocleFollowFills(space)
        let bounds =
            follows
            ? region
            : layoutBounds(on: screen, for: space, settings: settings)
        let tiled = state.effectiveTiledMembers(of: space)
        var context = settings.context(
            bounds: bounds,
            space: space,
            sticky: Set(state.windows.all.filter(\.isSticky).map(\.id)),
            session: sessionRatios(space.id),
            stackFlip: stackFlip(space.id),
            // A tiled-sticky traveler in front (#431) has a slot but
            // is never the membership-guarded `focused`; Scrolling's
            // pan and Monocle's park read it (#881), and
            // `persistScrollRest` reads this same input. Monocle
            // HOLDS the anchor across a float focus.
            focusedOverride: heldMonocleAnchor(
                state.focusAnchor(of: space, tiled: tiled),
                space: space,
                tiled: tiled
            ),
            // Freshly detected on every layout pass (#878):
            // adjacency is an input, never a cache, so a screen
            // plugged in or out is correct from the retile the
            // display change already triggers.
            screenNeighbors: neighbors(around: region, on: visible),
            // Confirmed app-enforced bounds (#677), read fresh
            // from the learner like the neighbors above: these
            // frames reach real windows, so the residue of a
            // refusal is placed rather than left at the slot
            // origin.
            sizeBounds: sizeBounds(for: tiled),
            // Where a layout parks: the frame the stash parks
            // against, never the shelf-reserved `bounds` (#2235).
            parkBounds: visible
        )
        // A FORCED (explicit-apply) pass probes past the
        // corroborated bounds once (#1055, owner ruling
        // 2026-08-28) — the flag is pass-scoped, set and
        // cleared by `retile(pass: .apply)` around its frame
        // computation, so every other `calculatedFrames`
        // caller keeps the generalized consume.
        context.probesBeyondBounds = probeBeyondBoundsPass
        context.travelers = Set(tiled).subtracting(
            state.localTiledMembers(of: space)
        )
        // A plate opens for the focus the user is in, never a
        // Space's focus on a screen they left (#3808).
        if context.focused == state.workspaces.lastFocused {
            context.plateOpener = context.focused
            context.plateOpened = context.focused.flatMap(openedPlate)
        }
        if follows { context.gaps = .none }
        return (space, tiled, context)
    }

    /// The fill-then-spill capacity (#437) of every track-mode
    /// space, keyed by id: how many windows its focused track
    /// holds before a spawn spills into a new track. It is
    /// geometry-derived (the space's display, `min_window_size`,
    /// inner gap, axis), so it lives here and is mirrored into the
    /// pure `StateCoordinator` before each event — spawn then reads
    /// a plain Int and no geometry leaks into the state core. Empty
    /// (skipped) when no space is in track mode, the common case.
    func trackCapacities(
        state: StateCoordinator
    ) -> [SpaceID: Int] {
        var caps: [SpaceID: Int] = [:]
        for space in state.workspaces.allSpaces
        where space.mode == .track {
            caps[space.id] = trackCapacity(for: space, state: state)
        }
        return caps
    }

    /// One space's fill-then-spill capacity, laid out on its own
    /// display (multi-monitor), for the spawn mirror and the
    /// track-entry seed (#437). Works before the mode flips — it
    /// reads only the usable area, min size, gap, and resolved
    /// axis, none of which depend on the current partition.
    func trackCapacity(
        for space: Space,
        state: StateCoordinator
    ) -> Int {
        // No display → unbounded: never spill, join and pile.
        guard let screen = Self.screen(for: space.id, in: state)
        else { return .max }
        let context = settings.context(
            bounds: layoutBounds(on: screen, for: space),
            space: space,
            sticky: [],
            session: sessionRatios(space.id),
            stackFlip: stackFlip(space.id)
        )
        return TrackLayout.trackCapacity(for: context)
    }

    /// The `NSScreen` a space lays out on: its assigned display's
    /// screen, else the main screen.
    static func screen(
        for space: SpaceID,
        in state: StateCoordinator
    ) -> NSScreen? {
        if let display = state.workspaces.display(of: space),
            let screen = screen(for: display)
        {
            return screen
        }
        return ScreenList.mainOrFirst
    }

    /// The `NSScreen` backing a display id, matched by
    /// `CGDirectDisplayID`.
    static func screen(for display: DisplayID) -> NSScreen? {
        ScreenList.all.first { $0.kiwiDisplayID == display }
    }

    /// The `NSScreen` a frame (AX coords) mostly sits on — the
    /// one whose visible area it overlaps most. Picks the
    /// animation's `DisplayLink` on multi-monitor. Nil when the
    /// frame overlaps no screen (a stashed corner may barely
    /// graze one; callers fall back to main).
    static func screen(containing frame: CGRect) -> NSScreen? {
        let screens = ScreenList.all
        let rects = screens.map(GeometryUtils.axVisibleFrame)
        guard
            let rect = GeometryUtils.rect(
                mostlyContaining: frame,
                among: rects
            )
        else { return nil }
        return zip(screens, rects).first { $0.1 == rect }?.0
    }

    /// Applies one frame through the shared animate-or-instant
    /// policy: animated when asked (and a screen exists),
    /// otherwise an instant, echo-tracked set with any
    /// in-flight animation cancelled. The single authority for
    /// this policy — `retile` and the floating keyboard resize
    /// both route here; never copy the branch. The animation
    /// screen is the display the target frame lands on (multi-monitor:
    /// one `DisplayLink` per monitor), falling back to main.
    ///
    /// `sizing` says why this frame is being applied (#593);
    /// it reaches `SizeStep` through the animation and decides
    /// whether a shrinking axis may slide instead of snapping.
    /// `.mayInstantSize` is the default because mismarking is asymmetric —
    /// see `BatchSizing`. `sizeLedFrom` makes the origin follow the
    /// app's answer to the size (`SizeLedWrite`, #2981). Returns
    /// whether the frame was written instantly, the verdict an
    /// ask's settle probe keys on (#2187).
    /// `latestWins` keeps at most one instant set per window
    /// waiting on the app's queue, at the newest frame (#3266).
    @discardableResult
    public func applyFrame(
        _ id: WindowID,
        from current: CGRect,
        to target: CGRect,
        animated: Bool,
        isNewWindow: Bool = false,
        sizing: BatchSizing = .mayInstantSize,
        sizeLedFrom run: SizeLedRun? = nil,
        latestWins: Bool = false
    ) -> Bool {
        applier.sizeLedRuns[id] = run
        noteWrite(id, target)
        // Reduce Motion takes the instant set, whose EUI hold the
        // engine's no-animation write lacks (#2187).
        if animated, !animation.reduceMotion(),
            let screen = Self.screen(containing: target)
                ?? ScreenList.mainOrFirst
        {
            // The slide is the newer ask: an instant set it
            // supersedes must not vouch for the window once the
            // slide has settled (#1912, `commandedFrame(of:)`).
            applier.clearInstantTarget(id)
            animation.animate(
                window: id,
                on: screen,
                from: current,
                to: target,
                isNewWindow: isNewWindow,
                sizing: sizing
            )
            return false
        } else {
            animation.cancel(window: id)
            applier.sizeLedRuns[id] = run  // cancel ended it
            // A parked corner may lie on a neighbour: no resend on
            // a park or an unpark, so a switch moves each window once.
            writeInstant(
                id,
                target,
                resend: !looksStashed(current) && !looksStashed(target)
                    && GeometryUtils.crosses(
                        from: current,
                        to: target,
                        among: allScreenBounds()
                    ),
                latestWins: latestWins
            )
            return true
        }
    }

    /// Sets a frame with no animation through the EUI-bracketed
    /// instant path, echo-tracked like animated frames, so an
    /// un-animated placement never triggers the app's own move
    /// animation. A right-corner park passes `setSize: false`:
    /// one AX call, not three (#1508).
    public func setFrame(
        _ id: WindowID,
        _ frame: CGRect,
        setSize: Bool = true,
        resend: Bool = false,
        latestWins: Bool = false
    ) {
        noteWrite(id, frame)
        writeInstant(
            id,
            frame,
            setSize: setSize,
            resend: resend,
            latestWins: latestWins
        )
    }

    /// What every engine frame write records, once per write: it
    /// retires the open size ask — the layout loop re-opens one
    /// with `recordAsk` after its own `applyFrame`, so only a LAYOUT
    /// frame is ever asked (#1694) — stamps the placement and tells
    /// the motion gate.
    private func noteWrite(_ id: WindowID, _ target: CGRect) {
        boundLearner.supersedeAsk(id)
        placements.stamp(id, target: target)
        motionGate.frameWritten(id)
    }

    /// The instant set alone, for a caller that already noted the
    /// write.
    private func writeInstant(
        _ id: WindowID,
        _ frame: CGRect,
        setSize: Bool = true,
        resend: Bool = false,
        latestWins: Bool = false
    ) {
        applier.applyInstant(
            id,
            frame,
            setSize: setSize,
            resend: resend,
            latestWins: latestWins
        )
    }

    /// The commanded frame of a recent instant set whose echo
    /// is still pending, nil otherwise (#881). The overlay
    /// syncs read it (`FollowSource.syncFrame`'s `commanded`)
    /// so a ring moves at the instant switch; the first
    /// self-echo clears it (`KiwiCore+Events`).
    func recentInstantTarget(_ id: WindowID) -> CGRect? {
        applier.instantTarget(id)
    }

    /// The last frame we sent `id` whose answer may be pending:
    /// an animation's target ahead of a recent instant set,
    /// since an animated apply leaves the instant ledger
    /// standing (#881, #1508). Nil once both have settled.
    func commandedFrame(of id: WindowID) -> CGRect? {
        animation.commandedFrame(window: id, includingHeldGlide: false)
            ?? recentInstantTarget(id)
    }

    /// See `recentInstantTarget`; called on the first self-echo.
    func clearInstantTarget(_ id: WindowID) {
        applier.clearInstantTarget(id)
    }

    /// The slots every visible space's layout assigns right now,
    /// unioned across all displays, without applying them. Used
    /// by drag / border / resize slot detection — a window on any
    /// display resolves to its correct slot. The retile issues
    /// `placedFrames` instead, which is these with a split
    /// layout's floor residue placed (#934).
    public func calculatedFrames(
        state: StateCoordinator
    ) -> [WindowID: CGRect] {
        visibleFrames(state: state, placed: false)
    }
}

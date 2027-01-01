import Foundation

/// Manages Spaces and their display assignment. Flat window arrays per space.
public struct WorkspaceManager: Sendable {
    private var spaces: [SpaceID: Space] = [:]
    /// The live order, a new Space last; `WorkspaceMapSealTests` pins
    /// cross-file internal access.
    var order: [SpaceID] = []
    /// The physical screens: the one list every physical read —
    /// NSScreen, WindowServer, parking, numbering — takes (#3517
    /// ruling 10).
    var displays: [DisplayID: Display] = [:]
    /// The placement targets derived from `displays` and
    /// `areaSplits`: one per area, one per unsplit screen. Written
    /// by `rebuildPlacements` alone.
    var placements: [PlacementID: Placement] = [:]
    /// Each split screen's areas, by fingerprint; a screen absent
    /// here is one area.
    var areaSplits: [String: ScreenSplit] = [:]
    var spacePlacement: [SpaceID: PlacementID] = [:]
    /// Space shown on currently focused display.
    public private(set) var activeSpace: SpaceID? {
        didSet { keyWrites += 1 }
    }
    /// Counts each time KiwiDesk set the focus or the active Space
    /// itself, to the same value included (#3847).
    private(set) var keyWrites = 0

    /// Spaces shown on non-focused placements (#multi-monitor). The
    /// invariant: `placement(of: activeSpace)` is never a key here;
    /// a placement absent from the map falls back to its
    /// first-assigned space.
    var secondaryShown: [PlacementID: SpaceID] = [:]

    /// Window holding system-wide focus (#414).
    public private(set) var lastFocused: WindowID?

    /// Every id `ensureSpace` was handed since `loadConfig` last
    /// cleared it, existing or not — so a reload's `create_space`
    /// of a space already live is still on record (#1509) — once
    /// each, in first-reference order, a Lua-owned config's Space
    /// order (#3625).
    var referenced: [SpaceID] = []

    /// The window focused immediately before `lastFocused` — a
    /// one-deep history, deliberately never a deeper walk-back:
    /// invisible self-reordering history is what the
    /// repeat-press-cycling ruling rejected, and one visible step
    /// back is the whole close-return promise
    /// (design-decisions ▸ Close-return focus).
    public private(set) var focusReturnCandidate: WindowID?

    public init() {}

    public var allSpaces: [Space] {
        order.compactMap { spaces[$0] }
    }

    public subscript(id: SpaceID) -> Space? {
        spaces[id]
    }

    /// Returns space, creating it on first use.
    @discardableResult
    public mutating func ensureSpace(
        _ id: SpaceID,
        mode: LayoutMode = .bsp
    ) -> Space {
        if !referenced.contains(id) { referenced.append(id) }
        if let existing = spaces[id] {
            return existing
        }
        let space = Space(id: id, mode: mode)
        spaces[id] = space
        order.append(id)
        if activeSpace == nil {
            activeSpace = id
        }
        return space
    }

    /// Sets layout mode; an actual mode CHANGE clears the viewport
    /// offset and stint state (#66, #128, #437); the session sizes
    /// are `KiwiCore.setSpaceMode`'s to clear (#2921). A same-mode
    /// set must NOT clear: profile/GUI applies call this densely
    /// over all live spaces, and an unconditional clear would snap
    /// every scrolling viewport home on any unrelated edit.
    public mutating func setMode(
        _ id: SpaceID,
        _ mode: LayoutMode,
        trackSeed: Set<WindowID>? = nil
    ) {
        guard spaces[id]?.mode != mode else { return }
        spaces[id]?.mode = mode
        spaces[id]?.maximized = nil  // #2448
        spaces[id]?.scrollRest = nil
        spaces[id]?.runHeads = []
        spaces[id]?.runTails = []
        // Every run weighs by `stackWeights` (#2541): one layout's
        // sizing must not reshape another's.
        spaces[id]?.resetSizing()
        spaces[id]?.handedBreaks = []
        let seed: Set<WindowID> =
            mode == .track
            ? (trackSeed ?? Set(spaces[id]?.windows ?? []))
            : []
        spaces[id]?.trackBreaks = seed
    }

    /// Activates space on its placement and shifts focus there.
    public mutating func activate(_ id: SpaceID) {
        ensureSpace(id)
        let newPlacement = spacePlacement[id]
        let oldPlacement = activeSpace.flatMap { spacePlacement[$0] }
        if let newPlacement, newPlacement != oldPlacement {
            if let oldPlacement, let old = activeSpace {
                secondaryShown[oldPlacement] = old
            }
            secondaryShown[newPlacement] = nil
        }
        activeSpace = id
    }

    /// Shows `id` on `display` (#1230, the secondary-display
    /// Desktop switch). Lives here because `WorkspaceMapSealTests`
    /// pins `secondaryShown` to the two `WorkspaceManager*` files:
    /// a stray write strands exactly the entries `assign(_:to:)`'s
    /// filter exists to drop.
    ///
    /// Refuses a space that does not live on that display — the
    /// same rule `activeSpace(on:)` reads with, since one space on
    /// two screens is the state that self-healing exists for. When
    /// the display holds the ACTIVE space the switch moves that
    /// instead, so the map's own invariant (the active display is
    /// never a key here) survives a swipe on the focused screen.
    /// On a split screen it shows `id` in its own area, through
    /// `show(_:on: PlacementID)` (#3517).
    public mutating func show(_ id: SpaceID, on display: DisplayID) {
        guard let placement = spacePlacement[id],
            placement.display == display
        else {
            ensureSpace(id)
            return
        }
        show(id, on: placement)
    }

    /// Removes space and clears display assignments.
    public mutating func removeSpace(_ id: SpaceID) {
        spaces[id] = nil
        order.removeAll { $0 == id }
        spacePlacement[id] = nil
        secondaryShown = secondaryShown.filter { $0.value != id }
        if activeSpace == id {
            activeSpace = order.first
        }
    }

    /// Space containing window, if any.
    public func space(of window: WindowID) -> SpaceID? {
        order.first { spaces[$0]?.windows.contains(window) == true }
    }

    /// Adds window after anchor or at end.
    public mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        after anchor: WindowID? = nil
    ) {
        remove(window)
        ensureSpace(id)
        spaces[id]?.insert(window, after: anchor)
    }

    /// Adds a returning window at its remembered rank (#1207).
    public mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        rank: Int,
        ranks: [WindowID: Int]
    ) {
        remove(window)
        ensureSpace(id)
        spaces[id]?.insert(window, rank: rank, ranks: ranks)
    }

    /// Adds window according to layout spawn placement policy.
    public mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        placement: SpawnPlacement
    ) {
        remove(window)
        ensureSpace(id)
        spaces[id]?.insert(window, placement: placement)
    }

    /// Adds window directly beside a member, else at the end (#4528).
    mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        _ side: NeighborSide,
        _ neighbor: WindowID,
        isTiled: (WindowID) -> Bool
    ) {
        remove(window)
        spaces[id]?.place(window, side, neighbor, isTiled: isTiled)
        spaces[id]?.insert(window, after: nil)
    }

    /// Adds window to track layout (#128, #437).
    public mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        trackRule: TrackParams.NewWindowTrack,
        trackPosition: SpawnPlacement,
        spillCapacity: Int?,
        trackCap: Int,
        isTiled: (WindowID) -> Bool
    ) {
        remove(window)
        ensureSpace(id)
        spaces[id]?.insertIntoTrack(
            window,
            rule: trackRule,
            position: trackPosition,
            spillCapacity: spillCapacity,
            trackCap: trackCap,
            isTiled: isTiled
        )
    }

    /// Removes window from containing space and clears focus trackers.
    public mutating func remove(_ window: WindowID) {
        if lastFocused == window { lastFocused = nil }
        if focusReturnCandidate == window { focusReturnCandidate = nil }
        guard let id = space(of: window) else { return }
        spaces[id]?.remove(window)
    }

    /// Hands the system focus to a maximized traveler a window closed
    /// over (#3035). No `Space.focused` write: a traveler is never
    /// one (#431).
    mutating func handFocusBack(toTraveler window: WindowID) {
        keyWrites += 1
        lastFocused = window
    }

    /// Re-keys window ID preserving slot and focus (#308).
    public mutating func rekey(_ old: WindowID, to new: WindowID) {
        if lastFocused == old { lastFocused = new }
        // The candidate follows a native-tab rekey like
        // `lastFocused`, or every tab switch silently kills it.
        if focusReturnCandidate == old { focusReturnCandidate = new }
        // A traveler's flag sits on a Space it is no member of (#3035).
        for id in order where spaces[id]?.maximized?.window == old {
            spaces[id]?.maximized?.window = new
        }
        guard let id = space(of: old) else { return }
        spaces[id]?.rekey(old, to: new)
    }

    public mutating func focus(_ window: WindowID, in id: SpaceID) {
        keyWrites += 1
        reportFocus(window, in: id)
    }

    /// Folds a macOS focus report: no write of KiwiDesk's, so uncounted.
    mutating func reportFocus(_ window: WindowID, in id: SpaceID) {
        guard spaces[id]?.windows.contains(window) == true else {
            return
        }
        // A re-focus of the already-focused window must not
        // collapse the history to itself.
        if lastFocused != window {
            focusReturnCandidate = lastFocused
        }
        spaces[id]?.focused = window
        lastFocused = window
    }

    /// Records `window` as `id`'s focus for its next visit and
    /// leaves the focus trackers alone: the #22 stamp for a window
    /// that held no focus, moved into a Space the user is not on
    /// (#1518).
    public mutating func stampFocus(
        _ window: WindowID,
        in id: SpaceID
    ) {
        guard spaces[id]?.windows.contains(window) == true else {
            return
        }
        spaces[id]?.focused = window
    }

    /// Re-asserts the focus trackers a batch of `add` calls
    /// cleared (#1230).
    ///
    /// `remove` nils `lastFocused` and `focusReturnCandidate`
    /// whenever the moved window holds them, which is right for a
    /// window LEAVING and wrong for one being re-homed inside the
    /// same state. A caller moving many windows at once restores
    /// them here rather than reaching the fields, which the
    /// seal keeps inside this file.
    ///
    /// Each value is re-asserted only where it still names a
    /// window state holds, and a Space's focus only where that
    /// Space still exists — a prune may have dropped it.
    ///
    /// Residue, stated so it is not re-derived: a window moved
    /// BETWEEN Spaces ends focused in neither — its old Space's
    /// focus went to a successor, and its new Space's held focus
    /// is restored over it — while `lastFocused` still names it.
    /// Correct for the restore, which moves windows back to
    /// Spaces that already had their own focus; weigh it before
    /// reusing this for a mover with different intent.
    mutating func restoreFocusTrackers(
        lastFocused: WindowID?,
        candidate: WindowID?,
        spaceFocus: [SpaceID: WindowID]
    ) {
        for (id, focused) in spaceFocus
        where spaces[id]?.windows.contains(focused) == true {
            spaces[id]?.focused = focused
        }
        if let lastFocused, space(of: lastFocused) != nil {
            self.lastFocused = lastFocused
        }
        if let candidate, space(of: candidate) != nil {
            focusReturnCandidate = candidate
        }
    }

    /// Puts `trackers` back, one that held nothing included (#3826).
    mutating func restore(_ trackers: FocusTrackers) {
        withSpace(trackers.space) { $0.focused = trackers.focused }
        lastFocused = trackers.lastFocused
        focusReturnCandidate = trackers.candidate
    }

    /// Mutates space in place.
    public mutating func withSpace(
        _ id: SpaceID,
        _ body: (inout Space) -> Void
    ) {
        guard var space = spaces[id] else { return }
        body(&space)
        spaces[id] = space
    }
}

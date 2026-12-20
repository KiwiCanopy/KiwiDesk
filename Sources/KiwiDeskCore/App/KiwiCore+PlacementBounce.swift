import AppKit
import Foundation

/// The placement-bounce distrust (#1161): an app answering where
/// KiwiDesk just PUT its window with a focus of its own, in a
/// cmd-tab's shape. The ruling and the measurements are in
/// `docs/design-decisions.md`; the obligations in
/// state-and-layout-focus-distrust.md. Split from
/// `KiwiCore+FocusEvents` at the
/// §2.1 ceiling; that handler consults `placementBounce` once and
/// answers through `reassertAgainstPlacementBounce`.
extension KiwiCore {
    /// The placement a clickless report for `id` is its app's
    /// reaction to, nil where it is not: an entry of ours within
    /// `PlacementLedger.echoWindow`, no click reached the window,
    /// no press brought its app forward (a Dock click, #3905, or a
    /// key press after the placement, #3914), and
    /// one of two arms. In the ACTIVE scrolling Space the live
    /// entry IS the verdict — a pan that moved the window, on
    /// screen or off, or a focus command that left it: the app
    /// answers either, and where it landed discriminates nothing
    /// (docs/design-decisions.md carries the measurements).
    /// Anywhere else — where a clickless focus is how a user
    /// REACHES a parked window — the placement lies past the edge
    /// AND the window refused it by origin.
    func placementBounce(_ id: WindowID, now: Date) -> CGRect? {
        guard let placed = tiler.placements.recent(id),
            !recentClickReached(id, now: now),
            let window = state.windows[id],
            !pressPicked(window.pid, id, now: now),
            // A show's first focus is its app starting it, never
            // an answer to our write — judged on both frames, the
            // echo of a restore of the show may trail its focus
            // (#1788).
            !presents(id, at: window.frame), !presents(id, at: placed)
        else { return nil }
        if let space = state.workspaces.space(of: id),
            space == state.workspaces.activeSpace,
            state.workspaces[space]?.mode == .scrolling
        {
            return placed
        }
        let tolerance = TilingEngine.retileTolerance
        let actual = window.frame
        let originRefused =
            abs(actual.minX - placed.minX) > tolerance
            || abs(actual.minY - placed.minY) > tolerance
        return placementCrossesEdge(placed, of: id) && originRefused
            ? placed : nil
    }

    /// Whether a press brought `pid`'s app forward inside the echo
    /// window (#3905): the announced pid names the app, a sibling
    /// process included (#1785). A key press counts only where it
    /// came after `id`'s placement (#3914): the key that moved
    /// focus and panned the row is no answer to the pan.
    func pressPicked(_ pid: pid_t, _ id: WindowID, now: Date) -> Bool {
        guard let picked = pressedActivation.pick(now: now) else {
            return false
        }
        if picked.byKey {
            guard let placedAge = tiler.placements.placedAge(id),
                now.timeIntervalSince(picked.at) < placedAge
            else { return false }
        }
        return eventLoop.names(picked.pid, appOf: pid, lookingUp: false)
    }

    /// The GUI's raise of an own window (#1281): the focus command
    /// FIRST, so the report arrives intended rather than as the
    /// clickless focus the arm above bounces. Gated like that arm
    /// — the window's Space is the active one, kept beside it so
    /// the two cannot drift — but on any mode: the command is the
    /// right raise wherever the Space is shown, and parked
    /// elsewhere a compliant own window is reached by its report.
    /// An UNTRACKED number is a closed own window about to be
    /// re-shown: it keeps its number, so its arrival is a return
    /// from a CLOSE, which the fold grants the focus a new window
    /// gets (#1414) — nothing is owed here (#1380's debt retired
    /// with that rule). The caller vouches the number is its own —
    /// the door's `allowed` map is that census. Bypasses the #292
    /// preflight on purpose; the caller fronts the window
    /// regardless. Returns whether Core answered the raise — true
    /// for the untracked number too, since the caller fronts it
    /// and the arrival does the rest; the caller's `forceFront`
    /// follows either way.
    @discardableResult
    public func focusOwnWindow(number: Int) -> Bool {
        guard let id = EventLoop.ownWindowID(number: number) else {
            return false
        }
        guard let space = state.workspaces.space(of: id) else {
            onLog(
                "own show: w\(id.raw) is closed — its return takes "
                    + "the focus (#1414)"
            )
            return true
        }
        guard space == state.workspaces.activeSpace else {
            return false
        }
        focusWindow(id, warp: false)
        return true
    }

    /// Keeps state on `intended` and re-asserts it with a DIRECT,
    /// unstamped raise — the #465 sibling-distrust shape: the app
    /// took key focus, so a state-only revert would split
    /// keystrokes from the ring, and the raise moves nothing, so
    /// it provokes no second bounce. A window macOS reported since
    /// is re-asserted instead (#3857). Renews the placement through
    /// the ledger's bounded door, so a still-reacting app stays
    /// distrusted while the chain still ends. False — nothing
    /// done, the caller honors the report — when the re-assert
    /// would switch Desktops (#1345).
    func reassertAgainstPlacementBounce(
        _ id: WindowID,
        intended: WindowID,
        placed: CGRect,
        effects: AppliedEffects
    ) -> Bool {
        guard let target = reassertOverReport(id, intended: intended, effects)
        else { return false }
        tiler.placements.renew(id)
        onLog(
            "focus: w\(id.raw) placement bounce distrusted; "
                + "re-asserting w\(target.raw)"
        )
        updateBorders()
        updateMarks()
        return true
    }
}

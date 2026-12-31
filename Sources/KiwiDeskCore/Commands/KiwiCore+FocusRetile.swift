import Foundation

/// The focus-driven retile's animation choice, split from
/// `KiwiCore+FocusRaise.swift` at the §2.1 ceiling.
extension KiwiCore {
    /// Whether a focus-driven re-layout animates. Scrolling's
    /// focus slide is toggleable (`on_scrolling`); Monocle
    /// animates under `stack` (the retile is a no-op, the raise
    /// is the visible change) but SNAPS under `park` (#881):
    /// park and un-park take the instant `applyInstant` path,
    /// keeping the raise-only feel instead of sliding windows
    /// to and from the corner. Used by
    /// `retileWithScrollDuration`'s non-scrolling branch — the
    /// scrolling branch swaps in `scrollDurationMS` and always
    /// animates when `on_scrolling` is set.
    var focusRetileAnimated: Bool {
        guard let space = activeSpace else { return true }
        switch space.mode {
        case .scrolling:
            return tiler.settings.animations.onScrolling
        case .monocle:
            return tiler.settings.resolvedMonocle(for: space.id)
                .hideStyle == .stack
        default:
            return true
        }
    }

    /// Retiles for a focus-driven layout, honouring
    /// `scrollDurationMS` when the active mode is scrolling and
    /// `onScrolling` is true — so scroll focus shifts animate at
    /// their own duration without touching the general one.
    ///
    /// Safe to call on MainActor: `retile()` is synchronous and
    /// reads `durationMS` at call time, so the transient swap
    /// cannot race anything. `sizing` is the caller's promise
    /// (#593): a focus that ended a maximize promises spring
    /// sizing (#2448).
    func retileWithScrollDuration(
        sizing: BatchSizing = .mayInstantSize,
        stateChange: Set<WindowID> = []
    ) {
        if activeSpace?.mode == .scrolling,
            tiler.settings.animations.onScrolling
        {
            let saved = tiler.animation.durationMS
            tiler.animation.durationMS =
                tiler.animation.scrollDurationMS
            retile(animated: true, sizing: sizing, stateChange: stateChange)
            tiler.animation.durationMS = saved
        } else {
            retile(
                animated: focusRetileAnimated,
                sizing: sizing,
                stateChange: stateChange
            )
        }
    }

    /// Whether this focus change leaves the target's own frame
    /// where it already is — the STATIONARY REVEAL: the target
    /// sits pinned at a wall (the vertical top, #139, or a
    /// screen seam, #878) while the pan slides the others away
    /// to uncover it. Only then does the raise defer. The frame
    /// comparison subsumes direction, edge topology AND the
    /// anchor: `follow` reveals wall-pinned targets in place,
    /// while a re-seating anchor (`start`/`center`/`end`) makes
    /// the same target TRAVEL to its seat — a moving target
    /// raises first so its motion stays on top, which a
    /// direction proxy got wrong. Compared against the SAME
    /// frames the retile is about to apply
    /// (`placedFrames`), within the engine's already-there
    /// tolerance; a window with no known frame yet reads as
    /// moving, so a raise is never lost. Distance is
    /// irrelevant, so an App Bar jump across several slots
    /// classifies exactly like a step. A first focus and the
    /// close-handoff (`previous == target`) never defer.
    func scrollTargetIsRevealed(
        _ target: WindowID,
        previous: WindowID?
    ) -> Bool {
        guard let previous, previous != target,
            let window = state.windows[target],
            let frame = tiler.placedFrames(
                state: state
            )[target]
        else { return false }
        // A window its animation draws elsewhere is not there yet,
        // whatever its app last reported (#4515).
        let drawn = tiler.animation.drawnFrame(window: target)
        return TilingEngine.close(drawn ?? window.frame, to: frame)
    }
}

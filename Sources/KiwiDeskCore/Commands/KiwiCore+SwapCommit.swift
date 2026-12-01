import Foundation

/// The one commit tail every keyboard swap shares, and the row
/// wrap (#3755): past a row's end the row layouts push, a
/// geometric one trades. Rows are Scrolling's and Monocle's order
/// and a Track's own track; a Track window alone in its track
/// moves the whole track, one sharing it trades.
extension KiwiCore {
    /// Swaps two members of `space` in its row and runs
    /// `finishSwap` — the directional swap's and the window-id
    /// one's (#2509). `stateChange` names a float trade's tiling
    /// window, which follows `on_state_change` rather than
    /// `on_window_swap` (#2887 ▸ Ruling 6).
    func commitSwap(
        _ a: WindowID,
        _ b: WindowID,
        in space: Space,
        stateChange: Set<WindowID> = []
    ) {
        let crossedZones = crossesStackBoundary(a, b, in: space)
        state.workspaces.withSpace(space.id) { $0.swap(a, b) }
        finishSwap(
            in: space,
            crossedZones: crossedZones,
            stateChange: stateChange
        )
    }

    /// Retiles after an order write a swap made and arms the
    /// z-order restore it owes — every swap write's one tail.
    func finishSwap(
        in space: Space,
        crossedZones: Bool = false,
        stateChange: Set<WindowID> = []
    ) {
        if stateChange.isEmpty {
            retile(animated: tiler.settings.animations.onWindowSwap)
        } else {
            retile(stateChange: stateChange)
        }
        // Every arm reads the active Space: a two-id swap in a
        // Space nobody is on scrambles nothing on screen (#2509).
        guard space.id == state.workspaces.activeSpace else { return }
        // A scrolling swap can push a window into an edge pile
        // whose stacking then goes stale (#150); a track swap
        // can scramble a track's overflow pile (#193); a stack
        // swap that crosses the master boundary scrambles the
        // cascade. All three gates are mode-exclusive.
        if space.mode == .scrolling {
            scheduleScrollingZOrderRestoreIfOverflowing()
        } else if space.mode == .track {
            scheduleTrackZOrderRestoreIfOverflowing()
        } else if crossedZones {
            scheduleZOrderRestore()
        }
    }

    /// Whether a step of `step` from `from` that landed on `to`
    /// went round the end; `Navigation.arrayStep` never lands on
    /// the origin, so index order is the step's own.
    static func isWrap(from: Int, to: Int, step: Int) -> Bool {
        step > 0 ? to < from : to > from
    }

    /// `focused` takes `target`'s place in `run` and the rest close
    /// up; a trade where `Space.push` refuses the run.
    func pushWrap(
        _ focused: WindowID,
        to target: WindowID,
        in run: [WindowID],
        space: Space
    ) {
        var pushed = false
        state.workspaces.withSpace(space.id) {
            pushed = $0.push(focused, to: target, in: run)
        }
        if pushed {
            finishSwap(in: space)
        } else {
            commitSwap(focused, target, in: space)
        }
    }

    /// The Track swap's commit: a push or a whole-track move at
    /// the wrap, else the trade every mid-row step makes.
    func commitTrackSwap(
        _ focused: WindowID,
        _ target: WindowID,
        step: Int,
        along: Bool,
        track: Int,
        ranges: [Range<Int>],
        tiled: [WindowID],
        space: Space
    ) {
        guard let from = tiled.firstIndex(of: focused),
            let to = tiled.firstIndex(of: target),
            Self.isWrap(from: from, to: to, step: step)
        else { return commitSwap(focused, target, in: space) }
        if along {
            let run = Array(tiled[ranges[track]])
            return pushWrap(focused, to: target, in: run, space: space)
        }
        var moved = false
        if ranges[track].count == 1 {
            state.workspaces.withSpace(space.id) {
                moved = $0.moveTrack(
                    [focused],
                    toFront: step > 0,
                    among: tiled
                )
            }
        }
        if moved {
            finishSwap(in: space)
        } else {
            commitSwap(focused, target, in: space)
        }
    }
}

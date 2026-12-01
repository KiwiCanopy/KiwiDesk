import Foundation

/// A swap past a row's end (#3755): the row layouts push, a
/// geometric one trades. Rows are Scrolling's and Monocle's
/// order and a Track's own track; a Track window alone in its
/// track moves the whole track, one sharing it trades.
extension KiwiCore {
    /// Whether a step of `step` from `from` that landed on `to`
    /// went round the end.
    static func isWrap(from: Int, to: Int, step: Int) -> Bool {
        step > 0 ? to < from : to > from
    }

    /// `focused` takes `target`'s place in `run` and the rest close
    /// up. A run holding a tiled-sticky traveler trades instead:
    /// the traveler is no member here to reorder (#414).
    func pushWrap(
        _ focused: WindowID,
        to target: WindowID,
        in run: [WindowID],
        space: Space
    ) {
        guard run.allSatisfy(space.windows.contains) else {
            commitSwap(focused, target, in: space)
            return
        }
        state.workspaces.withSpace(space.id) {
            $0.push(focused, to: target, in: run)
        }
        finishRowReorder(in: space)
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
        if let from = tiled.firstIndex(of: focused),
            let to = tiled.firstIndex(of: target),
            Self.isWrap(from: from, to: to, step: step)
        {
            if along {
                let run = Array(tiled[ranges[track]])
                pushWrap(focused, to: target, in: run, space: space)
                return
            }
            if ranges[track].count == 1,
                tiled.allSatisfy(space.windows.contains)
            {
                state.workspaces.withSpace(space.id) {
                    $0.moveTrack(
                        [focused],
                        toFront: step > 0,
                        among: tiled
                    )
                }
                finishRowReorder(in: space)
                return
            }
        }
        state.workspaces.withSpace(space.id) {
            $0.swap(focused, target)
        }
        finishRowReorder(in: space)
    }

    /// Retiles after a row write and restacks an overflowing
    /// edge pile it may have scrambled (#150, #193).
    func finishRowReorder(in space: Space) {
        retile(animated: tiler.settings.animations.onWindowSwap)
        if space.mode == .scrolling {
            scheduleScrollingZOrderRestoreIfOverflowing()
        } else if space.mode == .track {
            scheduleTrackZOrderRestoreIfOverflowing()
        }
    }
}

import Foundation

/// A stored undo arrangement rebased over a window that opened or
/// closed (#3601), through the live placement code so a step
/// replays the same edit the Space took.
extension SpaceArrangement {
    /// This arrangement with `window` gone, by `Space.remove`, so a
    /// track break hands on as it did live. Its BSP splits end with
    /// it, as a close ends the live store's (#3672), unless
    /// `keepingSplits`, as a minimize keeps them (#3878).
    func removing(
        _ window: WindowID,
        keepingSplits: Bool = false
    ) -> SpaceArrangement {
        guard windows.contains(window) else { return self }
        var space = scratch(focused: nil)
        space.remove(window)
        var sizes = sessionSizes
        if keepingSplits {
            return SpaceArrangement(space, sessionSizes: sizes)
        }
        sizes.ratios.bspSplits?.forget(window)
        if sizes.ratios.bspSplits?.isEmpty == true {
            sizes.ratios.bspSplits = nil
        }
        return SpaceArrangement(space, sessionSizes: sizes)
    }

    /// This arrangement with `window` placed by `placement` beside
    /// `anchor` — at the end when `anchor` is not a member — and
    /// carrying the per-window sizing `live` gave it.
    func inserting(
        _ window: WindowID,
        placement: SpawnPlacement,
        anchor: WindowID?,
        from live: SpaceArrangement
    ) -> SpaceArrangement {
        guard !windows.contains(window) else { return self }
        let focus = anchor.flatMap { windows.contains($0) ? $0 : nil }
        var space = scratch(focused: focus)
        space.insert(window, placement: placement)
        return SpaceArrangement(space, sessionSizes: sessionSizes)
            .carrying(window, from: live)
    }

    /// This arrangement with `window` back at `rank` counted among
    /// its own windows, at the end past them (#3882), carrying the
    /// per-window sizing `live` gave it.
    func inserting(
        _ window: WindowID,
        rank: Int,
        from live: SpaceArrangement
    ) -> SpaceArrangement {
        guard !windows.contains(window) else { return self }
        var space = scratch(focused: nil)
        space.putBack(
            window,
            at: rank,
            column: live.sharedColumns[window]
        )
        return SpaceArrangement(space, sessionSizes: sessionSizes)
            .carrying(window, from: live)
    }

    /// This arrangement with `old` renamed `new` (#3996), a native
    /// tab's rekey, through `Space.rekey` and the BSP splits' own
    /// rekey. Unchanged where `new` is already a member, so such a
    /// step still clears at the next undo.
    func rekeyed(_ old: WindowID, to new: WindowID) -> SpaceArrangement {
        guard windows.contains(old), !windows.contains(new) else {
            return self
        }
        var space = scratch(focused: nil)
        space.rekey(old, to: new)
        var sizes = sessionSizes
        sizes.ratios.bspSplits?.rekey(old, to: new)
        return SpaceArrangement(space, sessionSizes: sizes)
    }

    /// `window`'s per-window sizing as `live` holds it: a mirror of
    /// the window-keyed fields `SpaceArrangementParityTests` holds.
    private func carrying(
        _ window: WindowID,
        from live: SpaceArrangement
    ) -> SpaceArrangement {
        var out = self
        out.stackWeights[window] = live.stackWeights[window]
        out.runSizes[window] = live.runSizes[window]
        out.trackWeights[window] = live.trackWeights[window]
        out.sharedColumns[window] = live.sharedColumns[window]
        if live.trackBreaks.contains(window) {
            out.trackBreaks.insert(window)
        }
        if live.handedBreaks.contains(window) {
            out.handedBreaks.insert(window)
        }
        return out
    }

    /// A Space holding this arrangement, through `restore`, the
    /// parity-tested inverse of `init`.
    private func scratch(focused: WindowID?) -> Space {
        var space = Space(
            id: SpaceID("undo"),
            mode: mode,
            windows: windows,
            focused: focused
        )
        space.restore(self)
        return space
    }
}

import Foundation

/// The in-array reorders and the scrolling-rest release they
/// share (#1353). `swap` stays in `SpaceModel.swift` for the
/// track-boundary bookkeeping it carries; it calls the same
/// release, as Track's `moveTrack` does through `rewrite`.
extension Space {
    /// Forgets which slot the scrolling rest was measured
    /// against, so the next pass holds the viewport and pans only
    /// as far as visibility asks (#1353). A reorder is the user's
    /// act on a static row — the pair must visibly trade places
    /// — where `follow` otherwise holds the focused window's
    /// place on screen (#966). The census of callers is this
    /// file, `swap`, `replace` (#2509), `seat` (#2884),
    /// `place` (#4528), `join` and `putBack` (#4619);
    /// `ScrollSlotReleaseSeamTests` holds that
    /// no order write lives outside the model.
    public mutating func releaseScrollSlot() {
        scrollRest?.slot = nil
    }

    /// Ends the maximize: a write that rearranges the row moves a
    /// slot the maximized window hides (#2448). Every order write
    /// calls it — the ones that release the scroll slot and the
    /// mode-bound stack and track writes alike.
    public mutating func endMaximize() {
        maximized = nil
    }

    /// Moves window to clamped target index, as a column of its own
    /// on the far side of a shared one that index falls inside
    /// (#4619). A reorder, so it releases; an ARRIVAL seats through
    /// `insert` and keeps the slot (#1353).
    public mutating func move(_ window: WindowID, to index: Int) {
        guard let from = windows.firstIndex(of: window) else {
            return
        }
        leaveColumn(window)
        windows.remove(at: from)
        let clamped = min(max(index, 0), windows.count)
        windows.insert(
            window,
            at: clearOfColumns(clamped, clamped < from ? .before : .after)
        )
        releaseScrollSlot()
        endMaximize()
    }

    /// Seats a member that floated at the row's end where its rank
    /// puts it (#4236): an arrival among the tiles, so it keeps the
    /// scroll slot as `insert` does.
    public mutating func reseat(
        _ window: WindowID,
        rank: Int,
        ranks: [WindowID: Int],
        column: ColumnID? = nil
    ) {
        windows.removeAll { $0 == window }
        insert(window, rank: rank, ranks: ranks, column: column)
        endMaximize()
    }

    /// Rewrites the order of the `tiled` members to `stream`,
    /// leaving every other id in its slot — the App Bar drop's
    /// reorder. `stream` carries exactly the tiled members, or
    /// nothing is written. `moved`, the block the drop carried,
    /// settles its shared column (#4619).
    public mutating func reorder(
        tiled stream: [WindowID],
        among tiled: Set<WindowID>,
        moving moved: [WindowID]
    ) {
        guard stream.count == windows.filter(tiled.contains).count
        else {
            assertionFailure("reorder stream does not match slots")
            return
        }
        var reordered = stream.makeIterator()
        windows = windows.map { id in
            tiled.contains(id) ? (reordered.next() ?? id) : id
        }
        settleColumn(of: moved.filter(tiled.contains), in: stream)
        releaseScrollSlot()
        endMaximize()
    }

    /// Moves `window` to `target`'s place in `run`, the rest of the
    /// run closing up behind it — a row's wrap (#3755): `A B C D`,
    /// D onto A, gives `D A B C`. `run` lists members in array
    /// order, contiguous among the tiled ones. Refused — the caller
    /// trades — unless every id is a member (a tiled-sticky
    /// traveler is none, #414), only the run's head holds a track
    /// break, and none holds a handed one (#1387), whose departure
    /// record names its holder. The head's break and weight go to
    /// whatever heads the run now.
    public mutating func push(
        _ window: WindowID,
        to target: WindowID,
        in run: [WindowID]
    ) -> Bool {
        guard window != target,
            let at = run.firstIndex(of: target),
            run.contains(window),
            run.allSatisfy(windows.contains),
            !run.dropFirst().contains(where: trackBreaks.contains),
            !run.contains(where: handedBreaks.contains)
        else { return false }
        var next = run.filter { $0 != window }
        next.insert(window, at: min(at, next.count))
        if let old = run.first, let new = next.first, old != new {
            if trackBreaks.remove(old) != nil { trackBreaks.insert(new) }
            if let weight = trackWeights.removeValue(forKey: old) {
                trackWeights[new] = weight
            }
        }
        rewrite(next, over: run)
        settleColumn(of: [window], in: next)
        return true
    }

    /// Writes `order` into the slots `slots` hold, in array order,
    /// and releases as every reorder does.
    mutating func rewrite(_ order: [WindowID], over slots: [WindowID]) {
        let indices = slots.compactMap { windows.firstIndex(of: $0) }
            .sorted()
        for (index, id) in zip(indices, order) { windows[index] = id }
        releaseScrollSlot()
        endMaximize()
    }
}

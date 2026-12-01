import Foundation

/// The row wrap's order writes (#3755): a swap past a row's end
/// pushes rather than trades. Beside the track state writes
/// because a Track run keeps its head's break and weight.
extension Space {
    /// Moves `window` to `target`'s place in `run`, the rest of the
    /// run closing up behind it: `A B C D`, D onto A, gives
    /// `D A B C`. `run` lists members in array order, contiguous
    /// among the tiled ones; refused unless every id is a member.
    /// Whatever heads the run takes its break, handed mark and
    /// weight (#128, #1387).
    @discardableResult
    public mutating func push(
        _ window: WindowID,
        to target: WindowID,
        in run: [WindowID]
    ) -> Bool {
        guard window != target,
            let at = run.firstIndex(of: target),
            run.contains(window),
            run.allSatisfy(windows.contains)
        else { return false }
        var next = run.filter { $0 != window }
        next.insert(window, at: min(at, next.count))
        if let old = run.first, let new = next.first, old != new {
            handHead(from: old, to: new)
        }
        write(next, over: run)
        return true
    }

    /// Moves the track `run` to the front or the back of the
    /// track order, the other tracks shifting one along. `tiled`
    /// is every tiled member in array order; `run` one of its
    /// tracks. Every head moved is made explicit first, the
    /// implicit index-0 one included (`swapTracks`' rule).
    @discardableResult
    public mutating func moveTrack(
        _ run: [WindowID],
        toFront: Bool,
        among tiled: [WindowID]
    ) -> Bool {
        guard let head = run.first, let first = tiled.first,
            tiled.allSatisfy(windows.contains)
        else { return false }
        let rest = tiled.filter { !run.contains($0) }
        guard rest.count + run.count == tiled.count else {
            return false
        }
        trackBreaks.insert(first)
        trackBreaks.insert(head)
        write(toFront ? run + rest : rest + run, over: tiled)
        return true
    }

    /// Hands a run's head marks from `old` to `new`.
    private mutating func handHead(from old: WindowID, to new: WindowID) {
        if trackBreaks.remove(old) != nil { trackBreaks.insert(new) }
        if handedBreaks.remove(old) != nil { handedBreaks.insert(new) }
        if let weight = trackWeights.removeValue(forKey: old) {
            trackWeights[new] = weight
        }
    }

    /// Writes `order` into the slots `slots` hold, in array order.
    private mutating func write(
        _ order: [WindowID],
        over slots: [WindowID]
    ) {
        let indices = slots.compactMap { windows.firstIndex(of: $0) }
            .sorted()
        for (index, id) in zip(indices, order) { windows[index] = id }
        releaseScrollSlot()
        endMaximize()
    }
}

import Foundation

/// A Track wrap's whole-track move (#3755): a window alone in its
/// track is a card, and its track goes round to the far end.
extension Space {
    /// Moves the track `run` to the front or the back of the
    /// track order, the other tracks shifting one along. `tiled`
    /// is every tiled member in array order; `run` one of its
    /// tracks. Every head moved is made explicit first, the
    /// implicit index-0 one included (`swapTracks`' rule); weights
    /// and handed marks stay keyed to their heads.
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
        rewrite(toFront ? run + rest : rest + run, over: tiled)
        return true
    }
}

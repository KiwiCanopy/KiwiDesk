import Foundation

/// A Track wrap's whole-track move (#3755): a window alone in its
/// track is a card, and its track goes round to the far end.
extension Space {
    /// Moves the track `run` to the front or the back of the
    /// track order, the other tracks shifting one along. `tiled`
    /// is every tiled member in array order; `run` one of its
    /// tracks. The implicit index-0 head is made explicit first
    /// (`swapTracks`' rule): a lone track's head is either that one
    /// or holds a break already. Weights and handed marks stay
    /// keyed to their heads.
    @discardableResult
    public mutating func moveTrack(
        _ run: [WindowID],
        toFront: Bool,
        among tiled: [WindowID]
    ) -> Bool {
        guard let first = tiled.first, !run.isEmpty,
            tiled.allSatisfy(windows.contains)
        else { return false }
        let rest = tiled.filter { !run.contains($0) }
        guard rest.count + run.count == tiled.count else {
            return false
        }
        trackBreaks.insert(first)
        rewrite(toFront ? run + rest : rest + run, over: tiled)
        return true
    }
}

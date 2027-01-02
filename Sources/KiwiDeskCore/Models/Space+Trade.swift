import Foundation

/// The slot hand-over a trade between two Spaces is built from
/// (#2509): each window takes the other's slot, so neither row
/// changes shape.
extension Space {
    /// Puts `incoming` in `resident`'s slot — its index, its
    /// track break, its column and the weights keyed to it — and its Space
    /// focus where `resident` held it. A handed break becomes
    /// the newcomer's own, since a break leaving with its holder
    /// ends the hand-off (#1387). A no-op unless `resident` is a
    /// member and `incoming` is not.
    public mutating func replace(
        _ resident: WindowID,
        with incoming: WindowID
    ) {
        guard let index = windows.firstIndex(of: resident),
            !windows.contains(incoming)
        else { return }
        windows[index] = incoming
        if trackBreaks.remove(resident) != nil {
            trackBreaks.insert(incoming)
        }
        handedBreaks.remove(resident)
        if let weight = trackWeights.removeValue(forKey: resident) {
            trackWeights[incoming] = weight
        }
        if let weight = stackWeights.removeValue(forKey: resident) {
            stackWeights[incoming] = weight
        }
        runSizes.rename(resident, to: incoming)
        sharedColumns[incoming] = sharedColumns.removeValue(
            forKey: resident
        )
        if focused == resident { focused = incoming }
        releaseScrollSlot()
        endMaximize()
    }
}

extension Space {
    /// Seats `incoming` in `holder`'s slot while both are members:
    /// a KiwiHub swap's window arriving before the window it traded
    /// with departs (#2884). `incoming` gives up the slot its
    /// arrival placed it in, takes `holder`'s index ahead of it and
    /// the break, weights and run ends keyed to it, so `holder`'s
    /// later removal hands nothing on. A handed break becomes the
    /// newcomer's own, as in `replace`. A no-op unless both are
    /// members.
    public mutating func seat(
        _ incoming: WindowID,
        inSlotOf holder: WindowID
    ) {
        guard incoming != holder, windows.contains(incoming),
            windows.contains(holder)
        else { return }
        windows.removeAll { $0 == incoming }
        trackBreaks.remove(incoming)
        handedBreaks.remove(incoming)
        trackWeights[incoming] = nil
        stackWeights[incoming] = nil
        runSizes[incoming] = nil
        runHeads.remove(incoming)
        runTails.remove(incoming)
        guard let index = windows.firstIndex(of: holder) else { return }
        windows.insert(incoming, at: index)
        if trackBreaks.remove(holder) != nil {
            trackBreaks.insert(incoming)
        }
        handedBreaks.remove(holder)
        if let weight = trackWeights.removeValue(forKey: holder) {
            trackWeights[incoming] = weight
        }
        if let weight = stackWeights.removeValue(forKey: holder) {
            stackWeights[incoming] = weight
        }
        runSizes.rename(holder, to: incoming)
        sharedColumns[incoming] = sharedColumns.removeValue(
            forKey: holder
        )
        if runHeads.remove(holder) != nil { runHeads.insert(incoming) }
        if runTails.remove(holder) != nil { runTails.insert(incoming) }
        releaseScrollSlot()
        endMaximize()
    }
}

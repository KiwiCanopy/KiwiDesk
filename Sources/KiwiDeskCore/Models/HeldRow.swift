import Foundation

/// The windows a Space's hand-set sizes divide (#4236): its live
/// row, with each window that is away at the place it left, and the
/// breaks and labels that cut the row into columns. Derived for one check
/// and never stored; a window that never had a share, one floated by
/// a rule or an overlay, is not in it.
struct HeldRow: Sendable, Equatable {
    var windows: [WindowID]
    var trackBreaks: Set<WindowID> = []
    var sharedColumns: [WindowID: ColumnID] = [:]

    /// The runs whose members share a length, by layout.
    func runs(
        in mode: LayoutMode,
        masterCount: Int
    ) -> [ArraySlice<WindowID>] {
        switch mode {
        case .stack:
            let parts = StackLayout.partition(
                windows,
                masterCount: masterCount
            )
            return [parts.master] + (parts.stack.map { [$0] } ?? [])
        case .track:
            // Uncapped: a fold is the screen's, not the user's.
            let counts = TrackLayout.counts(
                of: windows,
                breaks: trackBreaks,
                cap: 0
            )
            return TrackLayout.ranges(of: counts).map { windows[$0] }
        case .scrolling:
            var end = 0
            return ColumnID.columns(of: windows, labels: sharedColumns)
                .map {
                    defer { end += $0.count }
                    return windows[end..<(end + $0.count)]
                }
        case .bsp, .monocle, .grid, .floating:
            return [windows[...]]
        }
    }
}

extension HeldRow {
    /// The per-window sizes that divide nothing in a row.
    struct Ended: Sendable, Equatable {
        /// The windows alone in their run: their own sizes end.
        var alone: Set<WindowID> = []
        /// One Track column at most is left: every width ends.
        var widths = false
    }

    func ended(in mode: LayoutMode, masterCount: Int) -> Ended {
        let runs = runs(in: mode, masterCount: masterCount)
        return Ended(
            alone: Set(runs.lazy.filter { $0.count < 2 }.joined()),
            widths: mode == .track && runs.count < 2
        )
    }
}

extension SpaceArrangement {
    /// This arrangement without the hand-set sizes that no longer
    /// divide windows of `row` (#4236): the one rule for the live
    /// sizes and for a stored undo step. A window outside `row`
    /// keeps its own.
    func endingEmptySizes(
        row: HeldRow,
        masterCount: Int
    ) -> SpaceArrangement {
        var out = self
        let ended = row.ended(in: mode, masterCount: masterCount)
        for window in ended.alone {
            out.stackWeights[window] = nil
            out.runSizes[window] = nil
        }
        if ended.widths { out.trackWeights = [:] }
        out.sessionSizes.ratios.endEmptySizes(
            row: row.windows,
            masterCount: masterCount
        )
        return out
    }
}

extension SessionRatios {
    /// Drops each ratio with one side empty in `row` (#4236).
    mutating func endEmptySizes(row: [WindowID], masterCount: Int) {
        // The last window divides nothing, so it owns no split.
        bspSplits?.keep(owners: Set(row.dropLast()))
        if bspSplits?.isEmpty == true { bspSplits = nil }
        let parts = StackLayout.partition(row, masterCount: masterCount)
        if parts.stack == nil { masterRatio = nil }
        guard row.count < 2 else { return }
        splitRatioH = nil
        splitRatioV = nil
        slotSize = nil
        gridColumnWeights = nil
        gridRowWeights = nil
    }
}

import Foundation

/// A Space's session sizes and the key they are filed under
/// (#2921), read for every Space at once
/// (`sessionSizingOfEverySpace`).
public struct SpaceSizing: Sendable, Equatable {
    public var key: SessionSizingKey
    public var ratios: SessionRatios

    /// For a caller that restores the row alone.
    static let none = SpaceSizing(
        key: SessionSizingKey(desktop: nil, arrangement: nil),
        ratios: SessionRatios()
    )
}

/// The part of a Space a layout undo puts back (#3515) and a held
/// Space's renumber and return carry (#4338, #4422): order,
/// mode and sizing, plus its session sizes and where they are
/// filed. Focus, the scroll rest and the run ends are left out —
/// a retile rewrites them, so a step holding them would never
/// match the Space again — and so is the Maximize, whose end and
/// return are its own doors' (#2676).
public struct SpaceArrangement: Sendable, Equatable {
    public var mode: LayoutMode
    public var windows: [WindowID]
    public var stackWeights: [WindowID: Double]
    public var runSizes: [WindowID: RunSize]
    public var trackBreaks: Set<WindowID>
    public var handedBreaks: Set<WindowID>
    public var trackWeights: [WindowID: Double]
    public var sharedColumns: [WindowID: ColumnID]
    /// A step taken under another Desktop or arrangement has
    /// another key, so it never matches after a switch or apply.
    public var sessionSizes: SpaceSizing

    public init(_ space: Space, sessionSizes: SpaceSizing) {
        mode = space.mode
        windows = space.windows
        stackWeights = space.stackWeights
        runSizes = space.runSizes
        trackBreaks = space.trackBreaks
        handedBreaks = space.handedBreaks
        trackWeights = space.trackWeights
        sharedColumns = space.sharedColumns
        self.sessionSizes = sessionSizes
    }
}

extension SpaceArrangement {
    /// This row with `block`'s behind it, each window keeping its own
    /// columns and shares (#4422); mode and session sizes are this
    /// row's. In Track `head`, the block's first tiled window, opens
    /// a column, or it would join this row's last one.
    func appending(
        _ block: SpaceArrangement,
        heading head: WindowID?
    ) -> SpaceArrangement {
        var out = self
        out.windows += block.windows
        out.stackWeights.merge(block.stackWeights) { own, _ in own }
        out.runSizes.merge(block.runSizes) { own, _ in own }
        out.trackBreaks.formUnion(block.trackBreaks)
        out.handedBreaks.formUnion(block.handedBreaks)
        out.trackWeights.merge(block.trackWeights) { own, _ in own }
        // A window that leaves its Space drops its label, so the two
        // rows never share one.
        out.sharedColumns.merge(block.sharedColumns) { own, _ in own }
        if mode == .track, !windows.isEmpty, let head {
            out.trackBreaks.insert(head)
        }
        return out
    }
}

extension Space {
    /// Puts `arrangement`'s order and sizing back (#3515) — a
    /// reorder, so it releases the scroll slot (#1353) and ends the
    /// Maximize. The mode is the caller's, through `setSpaceMode`;
    /// the members must already be this Space's, or nothing is
    /// written and it answers false.
    @discardableResult
    public mutating func restore(_ arrangement: SpaceArrangement) -> Bool {
        guard Set(arrangement.windows) == Set(windows) else {
            return false
        }
        windows = arrangement.windows
        stackWeights = arrangement.stackWeights
        runSizes = arrangement.runSizes
        trackBreaks = arrangement.trackBreaks
        handedBreaks = arrangement.handedBreaks
        trackWeights = arrangement.trackWeights
        sharedColumns = arrangement.sharedColumns
        releaseScrollSlot()
        endMaximize()
        return true
    }
}

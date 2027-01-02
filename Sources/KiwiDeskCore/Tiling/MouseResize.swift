import CoreGraphics

/// Mouse resize handling strategy for tiled windows.
public enum MouseResizeMode: String, Sendable, Codable, CaseIterable {
    /// Adjust layout parameter based on drag (default).
    case layout
    /// Animate window back into layout slot.
    case snapBack = "snap_back"
}

/// Layout parameter adjustment derived from mouse resize (#56, #128).
public enum ResizeAdjustment: Equatable, Sendable {
    /// A BSP window's growth in points across its width or height,
    /// and whether its leading edge is the one dragged: the split
    /// behind that edge moves (#3672).
    case bspSplitH(CGFloat, leading: Bool)
    case bspSplitV(CGFloat, leading: Bool)
    case masterRatio(CGFloat)
    case scrollSlot(CGFloat)
    /// The dragged window's share of its stack zone along the
    /// zone's own axis, in points (#941) — the `.trackAlong`
    /// shape for the stack layout.
    case stackWeight(CGFloat)
    case trackAcross(CGFloat)
    case trackAlong(CGFloat)
    /// A grid cell's growth in points across its columns or rows,
    /// and whether its leading edge is the one dragged (#763).
    case gridColumn(CGFloat, leading: Bool)
    case gridRow(CGFloat, leading: Bool)
}

/// Translates mouse resizes into layout adjustments (#56, #128, #3672).
public enum MouseResize {
    /// The edge a drag moved along one axis, the one that moved
    /// more — the side a resize along a run pushes or pulls on
    /// (#2709).
    public static func movedSide(
        from slot: CGRect,
        to frame: CGRect,
        vertical: Bool
    ) -> RunZone.PushSide {
        let leading =
            vertical
            ? abs(frame.minY - slot.minY) : abs(frame.minX - slot.minX)
        let trailing =
            vertical
            ? abs(frame.maxY - slot.maxY) : abs(frame.maxX - slot.maxX)
        return leading > trailing ? .start : .end
    }

    /// Minimum size delta to qualify as intentional resize gesture.
    public static let threshold: CGFloat = 10

    /// Whether frame difference exceeds resize threshold.
    public static func isResize(
        from slot: CGRect,
        to frame: CGRect
    ) -> Bool {
        abs(frame.width - slot.width) > threshold
            || abs(frame.height - slot.height) > threshold
    }

    /// Whether a drop in `mode` trades size with a neighbour, so
    /// an outer edge with nobody to trade with must snap back.
    /// Scrolling trades with nobody: one slot length serves the
    /// row, so any edge resizes it. Exhaustive on purpose — a new
    /// mode decides here, beside its `translate` case.
    public static func tradesWithNeighbors(
        _ mode: LayoutMode
    ) -> Bool {
        switch mode {
        case .bsp, .stack, .track: return true
        case .scrolling: return false
        case .monocle, .grid, .floating: return true
        }
    }

    /// Whether a drag along `vertical`'s axis in `mode` steps a
    /// zone along its own line, not a ratio `translate` maps that
    /// axis to: a Stack master zone lined up along the split has no
    /// zone step there (#2970). Exhaustive on purpose, as
    /// `tradesWithNeighbors` is.
    public static func stepsZone(
        _ mode: LayoutMode,
        stackSplitHorizontal: Bool,
        vertical: Bool
    ) -> Bool {
        switch mode {
        case .stack: return vertical == stackSplitHorizontal
        case .bsp, .track, .grid: return true
        case .scrolling, .monocle, .floating: return false
        }
    }

    /// Drops size changes from dragging an outer edge lacking
    /// neighbors — for modes that `tradesWithNeighbors` only. An
    /// axis that shrank stays where `shrinkTrades(vertical)` says
    /// someone beyond the slots takes the room (#2970); a grow on
    /// that edge still drops.
    public static func keepingInnerEdgeChanges(
        slot: CGRect,
        frame: CGRect,
        neighbors: [CGRect],
        shrinkTrades: (_ vertical: Bool) -> Bool
    ) -> CGRect {
        var result = frame
        let movedLeft =
            abs(frame.minX - slot.minX) > threshold
        let movedRight =
            abs(frame.maxX - slot.maxX) > threshold
        if movedLeft || movedRight {
            let ok =
                (movedLeft
                    && neighbors.contains {
                        $0.midX < slot.minX
                    })
                || (movedRight
                    && neighbors.contains {
                        $0.midX > slot.maxX
                    })
            if !ok, frame.width >= slot.width || !shrinkTrades(false) {
                result.size.width = slot.width
            }
        }
        // AX coordinates: minY is the top edge.
        let movedTop =
            abs(frame.minY - slot.minY) > threshold
        let movedBottom =
            abs(frame.maxY - slot.maxY) > threshold
        if movedTop || movedBottom {
            let ok =
                (movedTop
                    && neighbors.contains {
                        $0.midY < slot.minY
                    })
                || (movedBottom
                    && neighbors.contains {
                        $0.midY > slot.maxY
                    })
            if !ok, frame.height >= slot.height || !shrinkTrades(true) {
                result.size.height = slot.height
            }
        }
        return result
    }

    /// Whether a point lies in the resize border band of a rect.
    public static func nearEdge(
        _ point: CGPoint,
        of rect: CGRect,
        tolerance: CGFloat = 10
    ) -> Bool {
        let outer = rect.insetBy(
            dx: -tolerance,
            dy: -tolerance
        )
        let inner = rect.insetBy(
            dx: tolerance,
            dy: tolerance
        )
        return outer.contains(point)
            && !inner.contains(point)
    }

    /// The points a drag grew a window by across a Scrolling row,
    /// where that is the larger change: inside a shared column, its
    /// share of it (#4619).
    static func acrossRow(
        from slot: CGRect,
        to frame: CGRect,
        scrollVertical: Bool
    ) -> CGFloat? {
        let dw = frame.width - slot.width
        let dh = frame.height - slot.height
        let (along, across) = scrollVertical ? (dh, dw) : (dw, dh)
        guard abs(across) > abs(along), abs(across) > threshold
        else { return nil }
        return across
    }

    /// Translates frame change into layout parameter adjustment
    /// (#56, #222, #925).
    public static func translate(
        mode: LayoutMode,
        isMaster: Bool,
        stackSplitHorizontal: Bool,
        // Required on purpose (#925 review): a defaulted
        // discriminator lets a new call site silently classify a
        // horizontal-track drag with the vertical mapping.
        trackAxisVertical: Bool,
        // The scroll axis, required for the same reason: the slot
        // size runs along it, so a vertical row reads `dh`.
        scrollVertical: Bool,
        slot: CGRect,
        frame: CGRect,
        bounds: CGRect
    ) -> ResizeAdjustment? {
        let dw = frame.width - slot.width
        let dh = frame.height - slot.height
        switch mode {
        case .bsp:
            if abs(dw) >= abs(dh), abs(dw) > threshold {
                let side = movedSide(from: slot, to: frame, vertical: false)
                return .bspSplitH(dw, leading: side == .start)
            }
            if abs(dh) > threshold {
                let side = movedSide(from: slot, to: frame, vertical: true)
                return .bspSplitV(dh, leading: side == .start)
            }
            return nil
        case .stack:
            // The dominant delta decides, as bsp and track do:
            // split axis → ratio (#222), cross axis → the
            // dragged window's zone share (#941); the writer
            // owns whether that zone divides on it.
            let change = stackSplitHorizontal ? dw : dh
            let cross = stackSplitHorizontal ? dh : dw
            if abs(change) >= abs(cross), abs(change) > threshold {
                let sign: CGFloat = isMaster ? 1 : -1
                let extent =
                    stackSplitHorizontal
                    ? bounds.width : bounds.height
                return .masterRatio(sign * change / extent)
            }
            if abs(cross) > threshold {
                return .stackWeight(cross)
            }
            return nil
        case .scrolling:
            let along = scrollVertical ? dh : dw
            guard abs(along) > threshold else { return nil }
            return .scrollSlot(along)
        case .track:
            if trackAxisVertical {
                if abs(dw) >= abs(dh), abs(dw) > threshold {
                    return .trackAcross(dw)
                }
                if abs(dh) > threshold {
                    return .trackAlong(dh)
                }
            } else {
                if abs(dh) >= abs(dw), abs(dh) > threshold {
                    return .trackAcross(dh)
                }
                if abs(dw) > threshold {
                    return .trackAlong(dw)
                }
            }
            return nil
        case .grid:
            // The dominant delta decides, as bsp does; the edge
            // that moved more is the one dragged.
            if abs(dw) >= abs(dh), abs(dw) > threshold {
                return .gridColumn(
                    dw,
                    leading: movedSide(from: slot, to: frame, vertical: false)
                        == .start
                )
            }
            if abs(dh) > threshold {
                return .gridRow(
                    dh,
                    leading: movedSide(from: slot, to: frame, vertical: true)
                        == .start
                )
            }
            return nil
        case .monocle, .floating:
            return nil
        }
    }
}

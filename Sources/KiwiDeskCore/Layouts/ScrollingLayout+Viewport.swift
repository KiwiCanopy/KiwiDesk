import CoreGraphics

/// Viewport rest calculations and geometry queries for `ScrollingLayout`
/// (`TilingEngine.layoutInput`).
extension ScrollingLayout {
    /// Where the row is drawn: held by the fingers (#4515), else
    /// where its anchor rests it. The one reading of a context's
    /// offset; the pure `offset(anchor:…)` never sees the hold.
    static func drawnOffset(
        _ metrics: Metrics,
        context: LayoutContext
    ) -> CGFloat {
        context.heldScrollOffset
            ?? offset(
                anchor: context.scrolling.anchor,
                previous: context.scrollRest,
                focus: metrics.subject,
                along: metrics.along,
                size: metrics.focusedSpan,
                rowLength: metrics.rowLength,
                focusedPos: metrics.focusedPos
            )
    }

    /// The ends of the row's axis no window may cross (#878, #139).
    static func blockedEdges(
        _ neighbors: ScreenNeighbors,
        horizontal: Bool
    ) -> (leading: Bool, trailing: Bool) {
        horizontal
            ? (neighbors.left, neighbors.right)
            : (true, neighbors.bottom)
    }

    /// Computes viewport rest for `windows` without materializing frames
    /// (#66, #155, #966).
    /// Preserves existing offset for single-window spaces and floating focus
    /// (#141).
    static func viewportRest(
        for windows: [WindowID],
        in context: LayoutContext
    ) -> ScrollRest {
        if let row = ScrollRow(windows, in: context) {
            return viewportRest(for: row.standIns, in: row.context)
        }
        // A lone window that fills keeps the history for a second
        // arrival (#141); one kept at its slot rests like any row.
        guard !fillsAlone(windows, context: context) else {
            return context.scrollRest ?? ScrollRest(offset: 0)
        }
        let area = context.usable
        let horizontal = context.scrolling.axisIsHorizontal
        let metrics = metrics(
            for: windows,
            context: context,
            area: area,
            horizontal: horizontal
        )
        let value = drawnOffset(metrics, context: context)
        guard let focus = metrics.subject,
            let position = metrics.focusedPos
        else {
            return ScrollRest(
                offset: value,
                slot: context.scrollRest?.slot
            )
        }
        return ScrollRest(
            offset: value,
            focus: focus,
            position: position,
            restingOn: border(
                lead: value + position,
                span: metrics.focusedSpan,
                along: metrics.along
            )
        )
    }

    /// Evaluates which viewport border a slot rests against
    /// (#966). Leading is tested first as a RULING: a slot flush
    /// at both borders records `.leading` — the reader's eye
    /// anchors at the leading edge.
    static func border(
        lead: CGFloat,
        span: CGFloat,
        along: CGFloat
    ) -> ScrollRest.Border? {
        if abs(lead) <= edgeTolerance { return .leading }
        if abs(lead + span - along) <= edgeTolerance {
            return .trailing
        }
        return nil
    }

    /// Border-flush tolerance. Every compared value is the
    /// layout's own ideal geometry, so this absorbs accumulated
    /// rounding and nothing wider — a slot a VISIBLE distance from
    /// the edge must not read as flush.
    static let edgeTolerance: CGFloat = 0.5

    /// Whether the row reaches past the viewport along the scroll
    /// axis (#150), judged on the DRAWN offset: a short row under
    /// a fixed anchor can still hang off an edge (#1388).
    static func rowOverflows(
        for windows: [WindowID],
        in context: LayoutContext
    ) -> Bool {
        if let row = ScrollRow(windows, in: context) {
            return rowOverflows(for: row.standIns, in: row.context)
        }
        guard windows.count > 1 else { return false }
        let area = context.usable
        let horizontal = context.scrolling.axisIsHorizontal
        let m = metrics(
            for: windows,
            context: context,
            area: area,
            horizontal: horizontal
        )
        let value = drawnOffset(m, context: context)
        return value < -edgeTolerance
            || value + m.rowLength > m.along + edgeTolerance
    }
}

import CoreGraphics

/// A resize inside a shared Scrolling column (#4619), the command's
/// and the mouse's.
extension KiwiCore {
    /// The write for a window that shares a Scrolling column, along
    /// that column (#4619); nil along the row and for a window alone
    /// in its column, which resize the row's one slot length.
    func resizeColumnMember(
        _ window: WindowID,
        axis: String,
        delta: Double,
        space: Space,
        toward side: RunZone.PushSide
    ) -> CommandResponse? {
        guard space.mode == .scrolling,
            let found = runZone(of: window, axis: axis, in: space)
        else { return nil }
        return resizeInRun(
            window,
            axis: axis,
            delta: delta,
            toward: side,
            space: space,
            otherAxisDivides: true
        )
            ?? resizeFittingZone(
                window,
                zone: found.zone,
                context: found.context,
                axis: axis,
                delta: delta,
                toward: side,
                space: space
            )
    }

    /// Writes the drag as `id`'s share of the column it shares; false
    /// where the drag is the row's one slot length to change.
    func dragColumnMember(
        _ id: WindowID,
        slot: CGRect,
        frame: CGRect,
        in space: Space
    ) -> Bool {
        guard space.mode == .scrolling else { return false }
        let vertical = !rowIsHorizontal(space)
        guard
            let points = MouseResize.acrossRow(
                from: slot,
                to: frame,
                scrollVertical: vertical
            )
        else { return false }
        return resizeColumnMember(
            id,
            axis: vertical ? "x" : "y",
            delta: Double(points),
            space: space,
            toward: MouseResize.movedSide(
                from: slot,
                to: frame,
                vertical: !vertical
            )
        ) != nil
    }
}

import CoreGraphics

/// The row as it lies, for a picture of a Space (#4528). The issued
/// frames stack every slot past an edge on one sliver, since macOS
/// clips no window; a picture shows where each slot is.
extension ScrollingLayout {
    /// Every window's slot at the viewport's own offset, never held
    /// to an edge. A lone window that fills keeps its layout frame.
    static func rowFrames(
        for windows: [WindowID],
        in context: LayoutContext
    ) -> [WindowID: CGRect] {
        if let row = ScrollRow(windows, in: context) {
            return row.expand(
                rowFrames(for: row.standIns, in: row.context)
            )
        }
        guard !windows.isEmpty, !fillsAlone(windows, context: context)
        else {
            return ScrollingLayout().calculateGeometry(
                for: windows,
                in: context
            )
        }
        let area = context.usable
        let horizontal = context.scrolling.axisIsHorizontal
        let row = metrics(
            for: windows,
            context: context,
            area: area,
            horizontal: horizontal
        )
        let offset = drawnOffset(row, context: context)
        var frames: [WindowID: CGRect] = [:]
        for (index, window) in windows.enumerated() {
            frames[window] = slot(
                lead: offset + row.positions[index],
                span: row.spans[index],
                area: area,
                horizontal: horizontal
            )
        }
        return frames
    }
}

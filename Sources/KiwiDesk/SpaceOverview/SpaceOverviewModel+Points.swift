import CoreGraphics
import KiwiDeskCore

/// Points of the screens and of the Spaces drawn on them (#4528).
extension SpaceOverviewModel {
    func place(
        ofSpace id: SpaceID
    ) -> (column: SpaceOverviewColumn, index: Int)? {
        for column in columns {
            if let index = column.index(of: id) { return (column, index) }
        }
        return nil
    }

    func local(_ point: CGPoint, of column: SpaceOverviewColumn) -> CGPoint {
        CGPoint(
            x: point.x - column.frame.minX,
            y: point.y - column.frame.minY
        )
    }

    /// Where `frame` of a Space is drawn, global AX.
    func global(
        _ frame: CGRect,
        in index: Int,
        of column: SpaceOverviewColumn
    ) -> CGRect {
        column.geometry
            .rect(frame, in: index, pan: column.spaces[index].pan.x)
            .offsetBy(dx: column.frame.minX, dy: column.frame.minY)
    }

    /// The frame of a Space that a global `rect` stands for.
    func desk(
        _ rect: CGRect,
        in index: Int,
        of column: SpaceOverviewColumn
    ) -> CGRect {
        column.geometry.desk(
            rect.offsetBy(dx: -column.frame.minX, dy: -column.frame.minY),
            in: index,
            pan: column.spaces[index].pan.x
        )
    }
}

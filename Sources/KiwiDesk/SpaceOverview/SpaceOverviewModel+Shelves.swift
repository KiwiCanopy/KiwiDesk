import CoreGraphics
import KiwiDeskCore

/// Each Space's own bars (#4528), pictured one bar at a time: drawing
/// one costs a good part of a frame.
extension SpaceOverviewModel {
    /// Draws a bar of the Space in view that owes them, one that never
    /// had them first, then the nearest to its screen's middle;
    /// whether any is still owed.
    @discardableResult
    func readShelf() -> Bool {
        var owing = columns.flatMap { column in
            let geometry = column.geometry
            let screen = CGRect(origin: .zero, size: geometry.screen)
            return column.spaces.enumerated().compactMap { index, space in
                space.bars.isOwed && geometry.rect(index).intersects(screen)
                    ? (
                        space: space,
                        display: column.display,
                        distance: abs(Double(index) - column.offset.x)
                    ) : nil
            }
        }
        .sorted {
            ($0.space.bars.isDrawn ? 1 : 0, $0.distance)
                < ($1.space.bars.isDrawn ? 1 : 0, $1.distance)
        }[...]
        guard let next = owing.popFirst() else { return false }
        drawBar(of: next.space, on: next.display)
        return !owing.isEmpty || next.space.bars.isOwed
    }

    /// The Spaces the screens show, which the first frame draws whole.
    func readShownShelves() {
        for column in columns
        where column.spaces.indices.contains(column.zoomed) {
            let space = column.spaces[column.zoomed]
            while space.bars.isOwed { drawBar(of: space, on: column.display) }
        }
    }

    /// What every bar is drawn from moved: the appearance, or a
    /// display setting of macOS.
    func oweShelves() {
        for space in columns.flatMap(\.spaces) { space.bars.owe() }
        onChange()
    }

    private func drawBar(
        of space: SpaceOverviewSpace,
        on display: DisplayID
    ) {
        space.bars.drawOne(
            of: { doors.shelf(space.id) },
            with: { doors.picture($0, $1, display, $2) }
        )
    }
}

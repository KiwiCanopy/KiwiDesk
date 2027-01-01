import CoreGraphics
import KiwiDeskCore

/// Where a screen, a Space or a window stands in the Space overview.
extension SpaceOverviewModel {
    func column(of display: DisplayID) -> SpaceOverviewColumn? {
        columns.first { $0.display == display }
    }

    /// The column whose screen holds the global `point`.
    func column(at point: CGPoint) -> SpaceOverviewColumn? {
        columns.first { $0.frame.contains(point) }
    }

    /// The Space `id` is in: never the one that only makes room for it.
    func place(
        of id: WindowID
    ) -> (column: SpaceOverviewColumn, index: Int)? {
        for column in columns {
            if let index = column.spaces.firstIndex(where: {
                $0.atRest.contains { $0.id == id }
            }) {
                return (column, index)
            }
        }
        return nil
    }

    var selectedSpace: SpaceOverviewSpace? {
        selection.flatMap { selection in
            column(of: selection.display).flatMap { column in
                column.index(of: selection.space).map { column.spaces[$0] }
            }
        }
    }

    /// A selection whose window or Space went lands beside it, on
    /// another match while searching. `reload` speaks for it.
    func settleSelection() {
        if !query.isEmpty, let first = matches.first {
            let kept = selection?.window.flatMap {
                matches.contains($0) ? $0 : nil
            }
            // A match that went to another Space takes the ring along.
            guard kept.flatMap({ selectedSpace?.window($0) }) == nil,
                let (column, index) = place(of: kept ?? first)
            else { return }
            return select(
                kept ?? first,
                in: index,
                of: column,
                quiet: true
            )
        }
        guard let selection else { return }
        if let column = column(of: selection.display),
            let index = column.index(of: selection.space)
        {
            let space = column.spaces[index]
            let lives = selection.window.flatMap(space.window) != nil
            if !query.isEmpty {
                self.selection?.window = nil
            } else if !lives {
                self.selection?.window = space.landing
            }
            return
        }
        let column = column(of: selection.display) ?? columns.first
        if let column { land(on: column.middle, in: column, quiet: true) }
        if !query.isEmpty { self.selection?.window = nil }
    }
}

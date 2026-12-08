import CoreGraphics

/// A plated BSP window borrowing spare room across the nearest cut
/// on each side of its short axis, asked only where the layout
/// reshapes anyway: a window opened, closed or moved in or out
/// (#3822). A cut's far side may be a group, which resizes whole, as
/// any BSP cut does. The plate stays the last resort; the fit never
/// runs at a swap, a reveal or a resize. The ruling is
/// `docs/design-decisions.md` ▸ *An app's minimum plates a cell,
/// never moves a cut*, amended by #3822.
public enum BspPlateFit {
    /// One split's new ratio, under the window that owns it.
    public struct Write: Equatable, Sendable {
        public let owner: WindowID
        public let sideBySide: Bool
        /// The stored ratio, already through `store`.
        public let ratio: Double
        /// The plated window the write fits.
        public let borrower: WindowID
        /// The first window on the cut's far side, which gives room.
        public let lender: WindowID
    }

    /// The writes that fit `windows`' plated cells, in array order,
    /// one per split: a later window moving a split again replaces
    /// the earlier write, never re-plating its borrower. A plated
    /// window fits only where its floor on the one short axis is
    /// its corroborated learned minimum (`learnedFloor`, not a
    /// single refusal). It takes from its trailing cut first, then
    /// its leading one, never a run member's room: the whole
    /// shortfall with no window newly plated, or no write. `store`
    /// is the ratio store's clamp, which a write passes through
    /// first. `borrower` limits the fit to that window's writes,
    /// checked against the context the caller writes into.
    public static func fits(
        windows: [WindowID],
        in context: LayoutContext,
        borrower: WindowID? = nil,
        store: @escaping (Double) -> Double
    ) -> [Write] {
        var context = context
        let run = Set(
            BspLayout.zones(for: windows, in: context)?
                .flatMap(\.members) ?? []
        )
        let plated = CellPlates.cells(
            slots: cells(windows, context),
            windows: windows,
            parked: run,
            context: context
        )
        var writes: [Write] = []
        for id in windows
        where plated[id] != nil && borrower.map({ $0 == id }) ?? true {
            let search = Search(
                id: id,
                windows: windows,
                run: run,
                store: store
            )
            guard let found = search.fit(in: context) else { continue }
            let owners = Set(found.writes.map(\.owner))
            writes.removeAll { owners.contains($0.owner) }
            writes += found.writes
            context = found.context
        }
        return writes
    }

    static func cells(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> [WindowID: CGRect] {
        LayoutEngine.calculate(
            mode: .bsp,
            windows: windows,
            context: context
        )
    }
}

import CoreGraphics

/// Window or plate per cell (#3808): a split layout's shape
/// follows `min_window_size` alone, and a cell smaller than its
/// window's `plateFloor` on either axis shows a plate while the
/// window parks — or, while it has focus, opens at its own size
/// (`PlateOpening`). Derived each pass from the slots, never
/// stored. The argument is `docs/design-decisions.md` ▸ *An app's
/// minimum plates a cell, never moves a cut*.
public enum CellPlates {
    /// The issued frames with plated windows parked or opened, and
    /// each plated window's cell.
    public struct Resolved: Equatable, Sendable {
        public var frames: [WindowID: CGRect]
        public var plates: [WindowID: CGRect]
    }

    /// Whether `mode` plates: the split layouts, whose cells an
    /// app's minimum used to reshape.
    public static func applies(to mode: LayoutMode) -> Bool {
        switch mode {
        case .bsp, .stack, .track, .grid: true
        case .scrolling, .monocle, .floating: false
        }
    }

    /// `issued` with every window in `slots` whose cell is under
    /// its floor plated. `parked` names the windows a run already
    /// parks, which keep their frames. A plated window keeps the
    /// size its floor asks on both axes, so parking and opening
    /// move it without a resize.
    public static func resolve(
        slots: [WindowID: CGRect],
        issued: [WindowID: CGRect],
        windows: [WindowID],
        parked: Set<WindowID>,
        context: LayoutContext
    ) -> Resolved {
        let plates = cells(
            slots: slots,
            windows: windows,
            parked: parked,
            context: context
        )
        guard !plates.isEmpty else {
            return Resolved(frames: issued, plates: [:])
        }
        var frames = issued
        let corner = TilingEngine.optimalHideCorner(
            neighbors: context.screenNeighbors
        )
        let bounds = context.parkBounds ?? context.bounds
        for (id, cell) in plates {
            let own = CGRect(
                origin: cell.origin,
                size: size(of: id, cell: cell, context: context)
            )
            guard id == context.plateOpener else {
                frames[id] = TilingEngine.stashFrame(
                    own,
                    in: bounds,
                    corner: corner
                )
                continue
            }
            let live = windows.compactMap { other -> CGRect? in
                guard other != id, plates[other] == nil,
                    !parked.contains(other)
                else { return nil }
                return issued[other]
            }
            if let kept = context.plateOpened, kept.window == id,
                kept.holds(cell, own.size)
            {
                frames[id] = kept.frame
                continue
            }
            frames[id] = PlateOpening.frame(
                cell: cell,
                size: own.size,
                usable: context.usable,
                live: live,
                plates: plates.filter { $0.key != id }.map(\.value),
                gap: CGSize(
                    width: context.gaps.inner.horizontal,
                    height: context.gaps.inner.vertical
                )
            )
        }
        return Resolved(frames: frames, plates: plates)
    }

    /// The plated windows' cells: every window in `slots`, past
    /// those a run parks, whose cell is under its floor on either
    /// axis. The one verdict `resolve` and every parked reader take.
    public static func cells(
        slots: [WindowID: CGRect],
        windows: [WindowID],
        parked: Set<WindowID>,
        context: LayoutContext
    ) -> [WindowID: CGRect] {
        let tolerance = EffectiveSizeBound.matchTolerance
        var plates: [WindowID: CGRect] = [:]
        for id in windows where !parked.contains(id) {
            guard let cell = slots[id] else { continue }
            let floor = context.plateFloor(of: id)
            if cell.width + tolerance < floor.width
                || cell.height + tolerance < floor.height
            {
                plates[id] = cell
            }
        }
        return plates
    }

    /// A plated window's size, parked or opened: its cell raised
    /// to its floor on each axis.
    static func size(
        of id: WindowID,
        cell: CGRect,
        context: LayoutContext
    ) -> CGSize {
        let floor = context.plateFloor(of: id)
        return CGSize(
            width: max(cell.width, floor.width),
            height: max(cell.height, floor.height)
        )
    }
}

extension LayoutContext {
    /// The least size a window's cell must have to show it, not a
    /// plate (#3808): `min_window_size` raised to its corroborated
    /// learned minimum and its least settled refusal on each axis.
    /// A forced pass asks every window at its cell, so an apply
    /// never leaves one plated (#3808 ▸ Explicit apply); a
    /// traveler's is the setting (#944).
    public func plateFloor(of id: WindowID) -> CGSize {
        guard !travelers.contains(id), !probesBeyondBounds else {
            return CGSize(
                width: minWindowSize.along(horizontal: true),
                height: minWindowSize.along(horizontal: false)
            )
        }
        func axis(_ horizontal: Bool) -> CGFloat {
            max(
                learnedFloor(of: id, horizontal: horizontal),
                sizeBounds[id]?.refusedFloor(horizontal: horizontal) ?? 0
            )
        }
        return CGSize(width: axis(true), height: axis(false))
    }
}

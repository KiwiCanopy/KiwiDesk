import CoreGraphics

/// A plated BSP window borrowing its neighbour's spare room across
/// one split, asked only where the layout reshapes anyway: a window
/// opened, closed or moved in or out (#3822). The plate stays the
/// last resort; the fit never moves a cut the user is looking at.
/// The ruling is `docs/design-decisions.md` ▸ *An app's minimum
/// plates a cell, never moves a cut*, amended by #3822.
public enum BspPlateFit {
    /// One split's new ratio, under the window that owns it.
    public struct Write: Equatable, Sendable {
        public let owner: WindowID
        public let sideBySide: Bool
        /// The stored ratio, already through `store`.
        public let ratio: Double
        /// The plated window the write fits.
        public let borrower: WindowID
        /// The window across the split that gives the room.
        public let lender: WindowID
    }

    /// The writes that fit `windows`' plated cells, in array order,
    /// each split at most once. A plated window fits only where its
    /// floor on the one short axis is its corroborated learned
    /// minimum (`learnedFloor`, not a single refusal), the split
    /// `BspLayout.splitOwner` names has two single windows, neither
    /// a run member, and the lender keeps its own `plateFloor`:
    /// the whole shortfall, or no write. `store` is the ratio
    /// store's clamp, which a write passes through first.
    public static func fits(
        windows: [WindowID],
        in context: LayoutContext,
        store: (Double) -> Double
    ) -> [Write] {
        var context = context
        let run = Set(
            BspLayout.zones(for: windows, in: context)?
                .flatMap(\.members) ?? []
        )
        var slots = cells(windows, context)
        let plated = CellPlates.cells(
            slots: slots,
            windows: windows,
            parked: run,
            context: context
        )
        var spent: Set<WindowID> = []
        var writes: [Write] = []
        for id in windows where plated[id] != nil {
            guard
                let write = fit(
                    id,
                    windows: windows,
                    run: run,
                    slots: slots,
                    context: context,
                    store: store
                ), !spent.contains(write.owner)
            else { continue }
            var next = context
            next.bspSplits.set(
                write.ratio,
                of: write.owner,
                sideBySide: write.sideBySide
            )
            let after = cells(windows, next)
            guard holds(id, after, next), holds(write.lender, after, next)
            else { continue }
            spent.insert(write.owner)
            writes.append(write)
            context = next
            slots = after
        }
        return writes
    }

    /// The write that would fit `id`, before the whole-or-nothing
    /// check on the laid-out result.
    private static func fit(
        _ id: WindowID,
        windows: [WindowID],
        run: Set<WindowID>,
        slots: [WindowID: CGRect],
        context: LayoutContext,
        store: (Double) -> Double
    ) -> Write? {
        guard !run.contains(id), let cell = slots[id] else { return nil }
        let tolerance = EffectiveSizeBound.matchTolerance
        let floor = context.plateFloor(of: id)
        let shortX = cell.width + tolerance < floor.width
        let shortY = cell.height + tolerance < floor.height
        // One split moves along one axis: short on both, it plates.
        guard shortX != shortY else { return nil }
        let horizontal = shortX
        let need = horizontal ? floor.width : floor.height
        // A floor a single refusal set is no corroborated minimum.
        let bound = context.sizeBounds[id]
        let learned = horizontal ? bound?.minWidth : bound?.minHeight
        guard learned != nil,
            context.learnedFloor(of: id, horizontal: horizontal)
                + tolerance >= need,
            let split = BspLayout.splitOwner(
                of: id,
                horizontal: horizontal,
                edge: .either,
                windows: windows,
                in: context
            ), split.rest.count == 1, split.available > 0
        else { return nil }
        let lender = split.owner == id ? split.rest[0] : split.owner
        guard !run.contains(lender) else { return nil }
        let ownerLength = split.owner == id ? need : split.available - need
        let global = Double(
            context.minWindowSize.along(horizontal: horizontal)
        )
        let base = slots[split.owner].map {
            Double(horizontal ? $0.width : $0.height) / split.available
        }
        let proposed = Double(ownerLength) / split.available
        let capped = SplitDomain.cappedRatioWrite(
            proposed,
            base: base ?? proposed,
            available: split.available,
            minLow: global,
            minHigh: global
        )
        return Write(
            owner: split.owner,
            sideBySide: horizontal,
            ratio: store(capped.value),
            borrower: id,
            lender: lender
        )
    }

    /// Whether `id`'s cell in `slots` holds its `plateFloor`.
    private static func holds(
        _ id: WindowID,
        _ slots: [WindowID: CGRect],
        _ context: LayoutContext
    ) -> Bool {
        guard let cell = slots[id] else { return false }
        let tolerance = EffectiveSizeBound.matchTolerance
        let floor = context.plateFloor(of: id)
        return cell.width + tolerance >= floor.width
            && cell.height + tolerance >= floor.height
    }

    private static func cells(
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

import CoreGraphics

extension BspPlateFit {
    /// One plated window's borrow (#3822): its trailing cut moved as
    /// far as that side's windows keep their floors, then its leading
    /// cut for what is left. Lengths are solved by bisection over the
    /// laid-out result, so a group on the far side, or a deeper split
    /// sharing the gain, is measured rather than modelled.
    struct Search {
        let id: WindowID
        let windows: [WindowID]
        let run: Set<WindowID>
        let spent: Set<WindowID>
        let store: (Double) -> Double

        private var tolerance: CGFloat { EffectiveSizeBound.matchTolerance }

        /// The writes and the context they leave, or nil where the
        /// whole shortfall cannot be taken.
        func fit(
            in context: LayoutContext
        ) -> (writes: [Write], context: LayoutContext)? {
            guard !run.contains(id) else { return nil }
            let slots = BspPlateFit.cells(windows, context)
            guard let cell = slots[id] else { return nil }
            let floor = context.plateFloor(of: id)
            let shortX = cell.width + tolerance < floor.width
            let shortY = cell.height + tolerance < floor.height
            // One axis at a time: short on both, it plates.
            guard shortX != shortY else { return nil }
            let horizontal = shortX
            let need = horizontal ? floor.width : floor.height
            // A floor a single refusal set is no corroborated minimum.
            guard
                context.learnedFloor(of: id, horizontal: horizontal)
                    + tolerance >= need
            else { return nil }
            let before = plated(slots, context)
            let shape = Shape(windows, context)
            var context = context
            var writes: [Write] = []
            for edge in [BspLayout.SplitEdge.trailing, .leading] {
                guard
                    let cut = BspLayout.splitOwner(
                        of: id,
                        horizontal: horizontal,
                        edge: edge,
                        windows: windows,
                        in: context
                    ), lends(cut, edge: edge)
                else { continue }
                let found = take(
                    cut,
                    edge: edge,
                    need: need,
                    horizontal: horizontal,
                    before: before,
                    shape: shape,
                    in: context
                )
                guard let found else { continue }
                writes.append(found.write)
                context = found.context
                if length(in: context, horizontal) + tolerance >= need {
                    break
                }
            }
            let after = plated(BspPlateFit.cells(windows, context), context)
            guard !writes.isEmpty, after[id] == nil,
                Set(after.keys).isSubset(of: Set(before.keys)),
                Shape(windows, context) == shape
            else { return nil }
            return (writes, context)
        }

        /// Whether `cut`'s far side may give: no run member there and
        /// the split not yet written for an earlier window.
        private func lends(
            _ cut: BspLayout.SplitOwner,
            edge: BspLayout.SplitEdge
        ) -> Bool {
            guard !spent.contains(cut.owner), cut.available > 0 else {
                return false
            }
            let far = edge == .trailing ? cut.rest : [cut.owner]
            return run.isDisjoint(with: far)
        }

        /// `cut` moved toward the far side as far as the borrower
        /// needs, or as far as no window newly plates and the
        /// layout's shape — its splits and its run — holds.
        private func take(
            _ cut: BspLayout.SplitOwner,
            edge: BspLayout.SplitEdge,
            need: CGFloat,
            horizontal: Bool,
            before: [WindowID: CGRect],
            shape: Shape,
            in context: LayoutContext
        ) -> (write: Write, context: LayoutContext)? {
            let slots = BspPlateFit.cells(windows, context)
            guard let owned = slots[cut.owner] else { return nil }
            let start = Double(horizontal ? owned.width : owned.height)
            // The owner's length grows for a trailing cut, shrinks for
            // a leading one; `t` runs from no move to the whole room.
            let end = edge == .trailing ? cut.available : 0
            let room = abs(end - start)
            guard room > 0 else { return nil }
            func at(_ t: Double) -> LayoutContext {
                var next = context
                let length = start + (end - start) * t
                next.bspSplits.set(
                    store(length / cut.available),
                    of: cut.owner,
                    sideBySide: horizontal
                )
                return next
            }
            func keeps(_ next: LayoutContext) -> Bool {
                guard Shape(windows, next) == shape else { return false }
                let now = plated(BspPlateFit.cells(windows, next), next)
                return Set(now.keys).subtracting([id])
                    .isSubset(of: Set(before.keys))
            }
            func fits(_ t: Double) -> Bool {
                length(in: at(t), horizontal) + tolerance >= need
            }
            // Bisection assumes keeping and fitting each flip once
            // along the move; `finish` re-checks the point it lands on.
            var most = 1.0
            if !keeps(at(1)) {
                var low = 0.0
                var high = 1.0
                while (high - low) * room > Double(tolerance) {
                    let mid = (low + high) / 2
                    if keeps(at(mid)) { low = mid } else { high = mid }
                }
                most = low
            }
            guard most > 0 else { return nil }
            guard fits(most) else {
                return finish(cut, most, at, keeps)
            }
            // The least move that fits, inside what keeps.
            var low = 0.0
            var high = most
            while (high - low) * room > Double(tolerance) {
                let mid = (low + high) / 2
                if fits(mid) { high = mid } else { low = mid }
            }
            return finish(cut, high, at, keeps)
        }

        private func finish(
            _ cut: BspLayout.SplitOwner,
            _ t: Double,
            _ at: (Double) -> LayoutContext,
            _ keeps: (LayoutContext) -> Bool
        ) -> (write: Write, context: LayoutContext)? {
            let next = at(t)
            guard keeps(next),
                let ratio = next.bspSplits.ratio(
                    of: cut.owner,
                    sideBySide: cut.sideBySide
                )
            else { return nil }
            let lender = cut.owner == id ? cut.rest.first : cut.owner
            guard let lender else { return nil }
            let write = Write(
                owner: cut.owner,
                sideBySide: cut.sideBySide,
                ratio: ratio,
                borrower: id,
                lender: lender
            )
            return (write, next)
        }

        private func length(
            in context: LayoutContext,
            _ horizontal: Bool
        ) -> CGFloat {
            guard let cell = BspPlateFit.cells(windows, context)[id]
            else { return 0 }
            return horizontal ? cell.width : cell.height
        }

        private func plated(
            _ slots: [WindowID: CGRect],
            _ context: LayoutContext
        ) -> [WindowID: CGRect] {
            CellPlates.cells(
                slots: slots,
                windows: windows,
                parked: run,
                context: context
            )
        }
    }

    /// The layout's shape a fit keeps: each split's direction and
    /// the run's members, so no moved cut makes or dissolves a run.
    struct Shape: Equatable {
        let splits: [Bool]
        let run: [WindowID]

        init(_ windows: [WindowID], _ context: LayoutContext) {
            let plan = BspLayout.plan(windows, in: context)
            splits = plan.splits
            run = plan.zone?.members ?? []
        }
    }
}

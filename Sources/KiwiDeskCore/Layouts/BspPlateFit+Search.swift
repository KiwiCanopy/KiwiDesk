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

        private static let steps = 24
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
                Set(after.keys).isSubset(of: Set(before.keys))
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
        /// needs, or as far as no window newly plates.
        private func take(
            _ cut: BspLayout.SplitOwner,
            edge: BspLayout.SplitEdge,
            need: CGFloat,
            horizontal: Bool,
            before: [WindowID: CGRect],
            in context: LayoutContext
        ) -> (write: Write, context: LayoutContext)? {
            let slots = BspPlateFit.cells(windows, context)
            guard let owned = slots[cut.owner] else { return nil }
            let start = Double(horizontal ? owned.width : owned.height)
            // The owner's length grows for a trailing cut, shrinks for
            // a leading one; `t` runs from no move to the whole room.
            let end = edge == .trailing ? cut.available : 0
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
                let laid = BspPlateFit.cells(windows, next)
                guard laid.count == slots.count else { return false }
                let now = plated(laid, next)
                return Set(now.keys).subtracting([id])
                    .isSubset(of: Set(before.keys))
            }
            // The least move that fits, else the most that keeps.
            var low = 0.0
            var high = 1.0
            if keeps(at(1)),
                length(in: at(1), horizontal) + tolerance >= need
            {
                for _ in 0..<Self.steps {
                    let mid = (low + high) / 2
                    if length(in: at(mid), horizontal) + tolerance >= need {
                        high = mid
                    } else {
                        low = mid
                    }
                }
                return finish(cut, high, at, keeps)
            }
            for _ in 0..<Self.steps {
                let mid = (low + high) / 2
                if keeps(at(mid)) { low = mid } else { high = mid }
            }
            return low > 0 ? finish(cut, low, at, keeps) : nil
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
}

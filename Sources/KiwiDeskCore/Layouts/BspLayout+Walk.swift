import CoreGraphics

/// BSP's learned overflow (#3794): walking the windows in order,
/// at the first window whose following windows cannot fit beside
/// it at their learned floors, those windows become one run, one
/// per page, scrolling along the axis that is short. The count
/// overflow (#2542, `chain`) stays as it is and is walked first.
extension BspLayout {
    /// The least length along `horizontal`'s axis that
    /// `windows[start...]` take in their BSP arrangement: a split
    /// in `splits` along the axis adds its window's floor and the
    /// gap, one across it takes the larger, and the windows past
    /// the splits — a scrolled run, or the last window — their
    /// largest floor. The one fold the layout's walk and the floor
    /// heal share (`restMinimum`).
    static func tailMinimum(
        of windows: [WindowID],
        from start: Int,
        splits: [Bool],
        horizontal: Bool,
        gap: Double,
        floor: (WindowID) -> Double
    ) -> Double {
        guard start < windows.count else { return 0 }
        let past = windows[max(splits.count, start)...]
        var total = past.map(floor).max() ?? 0
        var depth = splits.count - 1
        while depth >= start {
            let own = floor(windows[depth])
            total =
                splits[depth] == horizontal
                ? own + gap + total : max(own, total)
            depth -= 1
        }
        return total
    }

    /// `counted` with its learned cut taken, if the walk finds one.
    static func walked(
        _ windows: [WindowID],
        counted: Plan,
        in context: LayoutContext
    ) -> Plan {
        guard let cut = learnedCut(windows, plan: counted, context)
        else { return counted }
        let depth = cut.depth
        let members = Array(windows[(depth + 1)...])
        let across = counted.splits[depth]
        var fixed = counted.fixed
        for member in members { fixed[member] = nil }
        // The run is as long along the split as its widest
        // member's floor there.
        let thickness =
            members.map {
                context.bspFloor(of: $0, horizontal: across)
            }.max() ?? 0
        var region = counted.regions[depth + 1]
        if let parts = divide(
            counted.regions[depth],
            sideBySide: across,
            owner: windows[depth],
            restFloor: thickness,
            context
        ) {
            fixed[windows[depth]] = parts.first
            region = parts.rest
        }
        // One cell the size of the region: one window per page.
        return Plan(
            fixed: fixed,
            zone: RunZone(
                members: members,
                region: region,
                vertical: !cut.horizontal,
                slots: [region]
            ),
            splits: Array(counted.splits[...depth]),
            regions: Array(counted.regions[...depth])
        )
    }

    /// The first depth whose following windows do not fit, at
    /// their learned floors on both axes, in the region every
    /// window up to it leaves at its own floor, and the axis the
    /// run scrolls along: the split's where that is short, else
    /// the other, which only the first split can be, since each
    /// deeper tail is no longer across than the one before. Its
    /// lengths are ratio-free, so a heal never moves them; a tail
    /// of one window, or one the count overflow already runs, is
    /// never cut.
    private static func learnedCut(
        _ windows: [WindowID],
        plan: Plan,
        _ context: LayoutContext
    ) -> (depth: Int, horizontal: Bool)? {
        let splits = plan.splits
        guard splits.count > 1 else { return nil }
        let tolerance = EffectiveSizeBound.matchTolerance
        var region = context.usable.size
        func gap(_ horizontal: Bool) -> CGFloat {
            horizontal
                ? context.gaps.inner.horizontal
                : context.gaps.inner.vertical
        }
        func need(from start: Int, _ horizontal: Bool) -> CGFloat {
            CGFloat(
                tailMinimum(
                    of: windows,
                    from: start,
                    splits: splits,
                    horizontal: horizontal,
                    gap: Double(gap(horizontal))
                ) { Double(context.bspFloor(of: $0, horizontal: horizontal)) }
            )
        }
        for depth in 0..<(splits.count - 1) {
            let across = splits[depth]
            let lead =
                context.bspFloor(of: windows[depth], horizontal: across)
                + gap(across)
            let rest = region.along(across) - lead
            if need(from: depth + 1, across) > rest + tolerance {
                return (depth, across)
            }
            if need(from: depth + 1, !across)
                > region.along(!across) + tolerance
            {
                return (depth, !across)
            }
            region.set(rest, along: across)
        }
        return nil
    }
}

extension LayoutContext {
    /// One window's floor for BSP's learned overflow (#3794): its
    /// corroborated `learnedFloor`, read alike on a forced pass so
    /// the layout never flips between split and run per apply, and
    /// a traveler's the setting (#944).
    func bspFloor(of id: WindowID, horizontal: Bool) -> CGFloat {
        travelers.contains(id)
            ? minWindowSize.along(horizontal: horizontal)
            : learnedFloor(of: id, horizontal: horizontal)
    }
}

extension CGSize {
    fileprivate func along(_ horizontal: Bool) -> CGFloat {
        horizontal ? width : height
    }

    fileprivate mutating func set(_ value: CGFloat, along horizontal: Bool) {
        if horizontal { width = value } else { height = value }
    }
}

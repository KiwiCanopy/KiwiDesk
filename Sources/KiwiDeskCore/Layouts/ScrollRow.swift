import CoreGraphics

/// A Scrolling row with shared columns (#4619) as the one value the
/// layout, the rest, the pan and the window order read: the row is
/// laid out over one window per column, its stand-in, and each
/// shared column then lays its members along its drawn slot. Pure.
struct ScrollRow {
    /// Every column's members, in row order.
    let columns: [[WindowID]]
    /// The window each column stands in the row as.
    let standIns: [WindowID]
    /// What the stand-ins are laid out with: a row of single
    /// windows, so a layout over it recurses no further.
    let context: LayoutContext
    private let full: LayoutContext

    /// Nil where every window has a column of its own.
    init?(_ tiled: [WindowID], in context: LayoutContext) {
        guard !context.sharedColumns.isEmpty else { return nil }
        let columns = ColumnID.columns(
            of: tiled,
            labels: context.sharedColumns
        )
        guard columns.count < tiled.count else { return nil }
        let remembered = context.scrollRest?.slot?.window
        var row = context
        row.sharedColumns = [:]
        standIns = columns.map { members in
            guard members.count > 1 else { return members[0] }
            if let focused = context.focused, members.contains(focused) {
                return focused
            }
            let shown = Self.shown(members, in: context)
            return shown.first { $0 == remembered }
                ?? shown.first ?? members[0]
        }
        for (members, id) in zip(columns, standIns) where members.count > 1 {
            row.columnMembers[id] = members
            // A step inside the column is no change of slot.
            if let remembered, members.contains(remembered) {
                row.scrollRest?.slot?.window = id
            }
        }
        self.columns = columns
        self.context = row
        full = context
    }

    /// Every window's frame, from the stand-ins' slots.
    func expand(_ slots: [WindowID: CGRect]) -> [WindowID: CGRect] {
        var frames: [WindowID: CGRect] = [:]
        for (members, id) in zip(columns, standIns) {
            guard let slot = slots[id] else { continue }
            guard members.count > 1 else {
                frames[id] = slot
                continue
            }
            frames.merge(
                Self.zone(members, in: slot, full).frames(in: full)
            ) { $1 }
        }
        return frames
    }

    /// The shared columns as the zones their members run along.
    var zones: [RunZone] {
        let slots = ScrollingLayout().calculateGeometry(
            for: standIns,
            in: context
        )
        return zip(columns, standIns).compactMap { members, id in
            guard members.count > 1, let slot = slots[id] else {
                return nil
            }
            return Self.zone(members, in: slot, full)
        }
    }

    /// The members of `standIn`'s column its run draws.
    func shown(of standIn: WindowID) -> [WindowID] {
        guard let index = standIns.firstIndex(of: standIn) else {
            return []
        }
        return Self.shown(columns[index], in: full)
    }

    /// The run's length is the area's, wherever the slot is drawn.
    private static func shown(
        _ members: [WindowID],
        in context: LayoutContext
    ) -> [WindowID] {
        guard members.count > 1,
            let run = zone(members, in: context.usable, context)
                .run(in: context)
        else { return members }
        return Array(members[run.visible])
    }

    private static func zone(
        _ members: [WindowID],
        in slot: CGRect,
        _ context: LayoutContext
    ) -> RunZone {
        RunZone(
            members: members,
            region: slot,
            vertical: context.scrolling.axisIsHorizontal,
            column: members.first.flatMap { context.sharedColumns[$0] }
        )
    }
}

extension LayoutContext {
    /// What `window`'s slot takes along the row when offered `size`:
    /// the widest answer of its column's members.
    func slotSpan(
        of window: WindowID,
        asking size: CGFloat,
        horizontal: Bool
    ) -> CGFloat {
        let generalizing = !probesBeyondBounds
        return (columnMembers[window] ?? [window]).map { member in
            let bound = sizeBounds[member]
            return
                (horizontal
                ? bound?.consumedWidth(
                    asking: size,
                    generalizing: generalizing
                )
                : bound?.consumedHeight(
                    asking: size,
                    generalizing: generalizing
                )) ?? size
        }.max() ?? size
    }
}

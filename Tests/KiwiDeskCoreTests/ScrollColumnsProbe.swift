import CoreGraphics

@testable import KiwiDeskCore

/// Test-only composition of a column's own run with a Scrolling row
/// (#4619, step 1). The row is today's `ScrollingLayout` over one
/// stand-in per column; each column then lays its members along its
/// drawn slot through `RunZone`.
struct ScrollColumnsProbe {
    /// Members of each column, in row order.
    let columns: [[WindowID]]
    /// The window that stands for each column in the row.
    let standIns: [WindowID]
    /// What the row is laid out with.
    let rowContext: LayoutContext
    let context: LayoutContext

    /// `joined` names the windows that share the column of the one
    /// before them, so an empty set is today's row.
    init(
        _ tiled: [WindowID],
        joined: Set<WindowID>,
        in context: LayoutContext
    ) {
        var columns: [[WindowID]] = []
        for id in tiled {
            if joined.contains(id), !columns.isEmpty {
                columns[columns.count - 1].append(id)
            } else {
                columns.append([id])
            }
        }
        let remembered = context.scrollRest?.slot?.window
        var row = context
        standIns = columns.map { members in
            members.first { $0 == context.focused }
                ?? members.first { $0 == remembered } ?? members[0]
        }
        for (members, id) in zip(columns, standIns) where members.count > 1 {
            row.sizeBounds[id] = Self.widest(members, in: context)
            // A step inside the column is no change of slot.
            if let remembered, members.contains(remembered) {
                row.scrollRest?.slot?.window = id
            }
        }
        self.columns = columns
        self.context = context
        rowContext = row
    }

    func frames() -> [WindowID: CGRect] {
        expand(
            ScrollingLayout().calculateGeometry(
                for: standIns,
                in: rowContext
            )
        )
    }

    /// The same row under the fingers.
    func pan() -> ScrollPan? { ScrollPan(standIns, in: rowContext) }

    func expand(_ slots: [WindowID: CGRect]) -> [WindowID: CGRect] {
        var result: [WindowID: CGRect] = [:]
        for (members, id) in zip(columns, standIns) {
            guard let slot = slots[id] else { continue }
            guard members.count > 1 else {
                result[id] = slot
                continue
            }
            result.merge(zone(members, in: slot).frames(in: context)) {
                $1
            }
        }
        return result
    }

    func zone(_ members: [WindowID], in slot: CGRect) -> RunZone {
        RunZone(
            members: members,
            region: slot,
            vertical: context.scrolling.axisIsHorizontal
        )
    }

    /// The bound of the member that takes the most of the slot; none
    /// where one member takes the whole slot.
    private static func widest(
        _ members: [WindowID],
        in context: LayoutContext
    ) -> EffectiveSizeBound? {
        let horizontal = context.scrolling.axisIsHorizontal
        let area = context.usable
        var bare = context
        bare.sizeBounds = [:]
        let size = ScrollingLayout.metrics(
            for: members,
            context: bare,
            area: area,
            horizontal: horizontal
        ).size
        func taken(_ bound: EffectiveSizeBound?) -> CGFloat {
            let general = !context.probesBeyondBounds
            return
                (horizontal
                ? bound?.consumedWidth(asking: size, generalizing: general)
                : bound?.consumedHeight(asking: size, generalizing: general))
                ?? size
        }
        return members.map { context.sizeBounds[$0] }
            .max { taken($0) < taken($1) } ?? nil
    }
}

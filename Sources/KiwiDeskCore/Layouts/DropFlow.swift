import CoreGraphics

/// Which way the order runs past one window on the screen (#4528):
/// what a window dropped on its edges lands before or after. The
/// frame shown beforehand and the drop both read it.
public struct DropFlow: Sendable, Equatable {
    /// The neighbors are left and right, else above and below.
    public let horizontal: Bool
    /// The next window is left or above.
    public let reversed: Bool

    public init(horizontal: Bool, reversed: Bool = false) {
        self.horizontal = horizontal
        self.reversed = reversed
    }

    /// The flow of each of `windows` as `mode` lays them out. One
    /// without an entry has no edge to drop on: a Space without
    /// tiling, or windows that pile over the whole area.
    static func flows(
        of windows: [WindowID],
        mode: LayoutMode,
        in context: LayoutContext
    ) -> [WindowID: DropFlow] {
        func all(horizontal: Bool) -> [WindowID: DropFlow] {
            Dictionary(
                uniqueKeysWithValues: windows.map {
                    ($0, DropFlow(horizontal: horizontal))
                }
            )
        }
        switch mode {
        case .bsp:
            return bsp(windows, context)
        case .stack:
            return stack(windows, context)
        case .track:
            let zones = TrackLayout.zones(for: windows, in: context) ?? []
            let placed = Set(
                zones.filter { !$0.piles(in: context) }.flatMap(\.members)
            )
            return all(horizontal: context.track.axis == .horizontal)
                .filter { placed.contains($0.key) }
        case .grid:
            return grid(windows, context)
        case .scrolling:
            return all(horizontal: context.scrolling.axisIsHorizontal)
        case .monocle:
            return all(horizontal: context.monocle.orientation == .horizontal)
        case .floating:
            return [:]
        }
    }

    /// Along the split a window owns; the last window's is the one a
    /// newcomer would make.
    private static func bsp(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> [WindowID: DropFlow] {
        let plan = BspLayout.plan(windows, in: context)
        var flows: [WindowID: DropFlow] = [:]
        for (depth, window) in windows.enumerated() {
            let horizontal: Bool
            if depth < plan.splits.count {
                horizontal = plan.splits[depth]
            } else if let zone = plan.zone {
                if zone.piles(in: context) { break }
                horizontal = !zone.vertical
            } else {
                horizontal = BspLayout.sideBySide(
                    plan.regions[depth],
                    depth: depth,
                    context
                )
            }
            flows[window] = DropFlow(horizontal: horizontal)
        }
        return flows
    }

    /// Along the lines it fills, across them where each holds one
    /// window. What its cells cannot hold scrolls along the last.
    private static func grid(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> [WindowID: DropFlow] {
        guard
            let shape = GridLayout.shape(
                // One alone is beside what comes next.
                count: max(windows.count, 2),
                in: context,
                capFloor: context.minWindowSize
            )
        else { return [:] }
        let fills = shape.rowMajor ? shape.columns > 1 : shape.rows == 1
        let run =
            shape.scrolls ? GridLayout.runStart(of: shape) : windows.count
        return Dictionary(
            uniqueKeysWithValues: windows.enumerated().map {
                ($1, .init(horizontal: $0 < run ? fills : shape.rowMajor))
            }
        )
    }

    /// Along its zone. A lone master's neighbors are across the
    /// border instead: what goes before it pushes it into the stack.
    private static func stack(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> [WindowID: DropFlow] {
        guard let zones = StackLayout.zones(for: windows, in: context)
        else { return [:] }
        let params = context.stack
        let position = params.stackPosition
        var flows: [WindowID: DropFlow] = [:]
        for zone in zones where !zone.piles(in: context) {
            let isMaster = zone.ordinal == 0
            let flow =
                isMaster && params.masterCount <= 1
                ? DropFlow(
                    horizontal: position.splitsHorizontally,
                    reversed: position == .left || position == .top
                )
                : DropFlow(
                    horizontal: !zone.vertical,
                    reversed: isMaster
                        && StackLayout.mirrorsMasterZone(params)
                )
            for member in zone.members { flows[member] = flow }
        }
        return flows
    }
}

import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// Which edge of a window is before it, checked against where the
/// layout really draws a window placed there (#4528).
@Suite("Drop flow (#4528)")
struct DropFlowTests {
    private let ids = (1...3).map { WindowID(UInt32($0)) }
    private let newcomer = WindowID(9)

    private func context(
        _ change: (inout LayoutContext) -> Void
    ) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1600, height: 1000)
        )
        change(&context)
        return context
    }

    private func flows(
        _ mode: LayoutMode,
        _ context: LayoutContext
    ) -> [WindowID: DropFlow] {
        DropFlow.flows(of: ids, mode: mode, in: context)
    }

    /// Whether a newcomer placed after `target` is drawn past it on
    /// the side the flow names.
    private func landsAfter(
        _ target: WindowID,
        _ flow: DropFlow,
        _ layout: some LayoutSystem,
        _ context: LayoutContext
    ) throws -> Bool {
        var order = ids
        let index = try #require(order.firstIndex(of: target))
        order.insert(newcomer, at: index + 1)
        let frames = layout.calculateGeometry(for: order, in: context)
        let old = try #require(frames[target])
        let new = try #require(frames[newcomer])
        let step =
            flow.horizontal ? new.midX - old.midX : new.midY - old.midY
        return flow.reversed ? step < 0 : step > 0
    }

    @Test(
        "BSP: along the split the window owns",
        arguments: BspParams.Strategy.allCases
    )
    func bsp(_ strategy: BspParams.Strategy) throws {
        let context = context { $0.bsp.strategy = strategy }
        let flows = flows(.bsp, context)
        #expect(ids.map { flows[$0]?.horizontal } == [true, false, true])
        for id in ids {
            let flow = try #require(flows[id])
            #expect(try landsAfter(id, flow, BspLayout(), context))
        }
    }

    @Test(
        "Stack: a lone master's next is across the border",
        arguments: StackParams.StackPosition.allCases
    )
    func loneMaster(_ position: StackParams.StackPosition) throws {
        let context = context {
            $0.stack.stackPosition = position
            $0.stack.masterCount = 1
        }
        let flows = flows(.stack, context)
        for id in ids.prefix(2) {
            let flow = try #require(flows[id])
            #expect(try landsAfter(id, flow, StackLayout(), context))
        }
        #expect(flows[ids[0]]?.horizontal != flows[ids[1]]?.horizontal)
    }

    /// Mirrored masters run from the border (#313).
    @Test("Stack: several masters run along their zone, mirrored or not")
    func mirrored() {
        for (position, reversed) in [
            (StackParams.StackPosition.left, true), (.right, false),
        ] {
            let context = context {
                $0.stack.stackPosition = position
                $0.stack.masterOrientation = .horizontal
                $0.stack.masterCount = 2
            }
            let flows = flows(.stack, context)
            #expect(
                flows[ids[0]]
                    == DropFlow(horizontal: true, reversed: reversed)
            )
            #expect(flows[ids[2]] == DropFlow(horizontal: false))
        }
    }

    @Test(
        "Track, Grid and Scrolling: along the line the next one joins",
        arguments: [LayoutMode.track, .grid, .scrolling],
        [true, false]
    )
    func lines(_ mode: LayoutMode, horizontal: Bool) throws {
        let context = context {
            $0.track.axis = horizontal ? .horizontal : .vertical
            $0.grid.splitDirection = horizontal ? .horizontal : .vertical
            $0.scrolling.orientation = horizontal ? .horizontal : .vertical
        }
        let first = ids[0]
        let flow = try #require(flows(mode, context)[first])
        #expect(flow == DropFlow(horizontal: horizontal))
        let lands =
            switch mode {
            case .track:
                try landsAfter(first, flow, TrackLayout(), context)
            case .grid: try landsAfter(first, flow, GridLayout(), context)
            default:
                try landsAfter(first, flow, ScrollingLayout(), context)
            }
        #expect(lands)
    }

    /// Filling rows of one cell, the next window is below.
    @Test(
        "Grid: one line across the fill turns the flow",
        arguments: [true, false]
    )
    func gridOfOneLine(_ rows: Bool) throws {
        let context = context {
            $0.grid.type = .rigid
            $0.grid.splitDirection = rows ? .horizontal : .vertical
            $0.grid.columns = rows ? 1 : 5
            $0.grid.rows = rows ? 5 : 1
        }
        let flow = try #require(flows(.grid, context)[ids[0]])
        #expect(flow == DropFlow(horizontal: !rows))
        #expect(try landsAfter(ids[0], flow, GridLayout(), context))
    }

    /// The cells run out after the first row of one.
    @Test("Grid: windows past the cells run along the last line")
    func gridOverflow() throws {
        let context = context {
            $0.grid.type = .rigid
            $0.grid.splitDirection = .horizontal
            $0.grid.columns = 1
            $0.grid.rows = 2
        }
        let flows = flows(.grid, context)
        #expect(ids.map { flows[$0]?.horizontal } == [false, true, true])
    }

    @Test("Monocle follows its setting, windows in one pile have no edge")
    func without() {
        for horizontal in [true, false] {
            let context = context {
                $0.monocle.orientation = horizontal ? .horizontal : .vertical
            }
            #expect(
                flows(.monocle, context)[ids[1]]
                    == DropFlow(horizontal: horizontal)
            )
        }
        #expect(flows(.floating, context { _ in }).isEmpty)
        let small = context {
            $0.bounds = CGRect(x: 0, y: 0, width: 120, height: 90)
        }
        for mode in [LayoutMode.track, .grid, .stack] {
            #expect(flows(mode, small).isEmpty, "\(mode)")
        }
    }

    /// The area holds the zone side by side, never one window in it.
    @Test(
        "windows of a zone that piles have no edge",
        arguments: [LayoutMode.bsp, .track, .stack]
    )
    func piled(_ mode: LayoutMode) {
        let low = context {
            $0.bounds = CGRect(x: 0, y: 0, width: 1600, height: 120)
            $0.track.axis = .vertical
            $0.stack.masterOrientation = .vertical
            $0.stack.stackPosition = .right
            $0.stack.masterCount = 2
        }
        if mode == .bsp {
            let small = context {
                $0.bounds = CGRect(x: 0, y: 0, width: 120, height: 90)
            }
            #expect(flows(mode, small).isEmpty)
        } else {
            #expect(flows(mode, low).isEmpty)
        }
    }
}

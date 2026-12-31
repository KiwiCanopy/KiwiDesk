import CoreGraphics
import Testing

@testable import KiwiDeskCore

private let ids = (1...9).map { WindowID(UInt32($0)) }

/// A picture of a Scrolling Space shows each slot where it lies
/// (#4528), the third past an edge apart from the fourth, where the
/// issued frames stack them on one sliver.
@Suite("Scrolling row frames for a picture (#4528)")
struct ScrollingRowFramesTests {
    /// 1000 pt usable, 400 pt slots, no inner gap, window 5 focused.
    private func context(
        _ edit: (inout LayoutContext) -> Void = { _ in }
    ) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1020, height: 1080),
            gaps: .uniform(10),
            focused: ids[4]
        )
        context.scrolling.appBar.visibility = .hidden
        context.scrolling.slotSize = .points(400)
        context.gaps.inner.horizontal = 0
        context.minWindowSize = 300
        edit(&context)
        return context
    }

    @Test("Three slots past each edge keep their places")
    func rowRunsOn() throws {
        let context = context()
        let row = ScrollingLayout.rowFrames(for: ids, in: context)
        let leads = try ids.map { try #require(row[$0]).minX }
        #expect(zip(leads, leads.dropFirst()).allSatisfy { $1 - $0 == 400 })
        // Control: the issued frames pile the far ones.
        let issued = ScrollingLayout().calculateGeometry(
            for: ids,
            in: context
        )
        #expect(issued[ids[0]]?.minX == issued[ids[1]]?.minX)
        #expect(issued[ids[8]]?.minX == issued[ids[7]]?.minX)
        // A slot in full view is where the engine puts it.
        let area = context.usable
        let whole = ids.filter { row[$0].map(area.contains) == true }
        #expect(whole.contains(ids[4]))
        #expect(whole.allSatisfy { row[$0] == issued[$0] })
    }

    @Test("A row the fingers hold lies where they have it (#4551)")
    func heldRow() throws {
        let free = ScrollingLayout.rowFrames(for: ids, in: context())
        let held = ScrollingLayout.rowFrames(
            for: ids,
            in: context { $0.heldScrollOffset = -130 }
        )
        let first = try #require(held[ids[0]]).minX
        #expect(first == context().usable.minX - 130)
        #expect(first != free[ids[0]]?.minX)
        #expect(held[ids[8]]?.minX == first + 8 * 400)
    }

    @Test("A screen beside the row changes nothing")
    func neighborsDoNotClamp() {
        let walled = context {
            $0.screenNeighbors = ScreenNeighbors(left: true, right: true)
        }
        #expect(
            ScrollingLayout.rowFrames(for: ids, in: walled)
                == ScrollingLayout.rowFrames(for: ids, in: context())
        )
    }

    @Test("A lone window fills as the layout fills it")
    func loneWindowFills() {
        let context = context {
            $0.scrolling.fillWhenAlone = true
            $0.focused = ids[0]
        }
        #expect(
            ScrollingLayout.rowFrames(for: [ids[0]], in: context)
                == [ids[0]: context.usable]
        )
    }
}

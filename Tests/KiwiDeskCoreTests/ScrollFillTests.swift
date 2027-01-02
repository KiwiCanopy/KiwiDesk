import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// "Fill the screen when there's room" on a short row (#4619).
@Suite("Scrolling fills a short row (#4619)")
struct ScrollFillTests {
    private let tiled = (1...3).map { WindowID($0) }

    private func context(
        _ anchor: ScrollingParams.Anchor,
        fills: Bool = true
    ) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1000, height: 800),
            gaps: .uniform(0),
            focused: tiled[0],
            minWindowSize: 100
        )
        context.gaps.inner.horizontal = 20
        context.scrolling.slotSize = .points(200)
        context.scrolling.anchor = anchor
        context.scrolling.fillWhenAlone = fills
        return context
    }

    private func widths(
        _ count: Int,
        _ context: LayoutContext
    ) -> [CGFloat] {
        let row = Array(tiled.prefix(count))
        let frames = ScrollingLayout().calculateGeometry(
            for: row,
            in: context
        )
        return row.map { frames[$0]?.width ?? 0 }
    }

    @Test("Follow stretches a short row, a fixed anchor one column")
    func anchors() {
        #expect(widths(1, context(.follow)) == [1000])
        #expect(widths(2, context(.follow)) == [490, 490])
        #expect(widths(3, context(.follow)) == [320, 320, 320])
        for anchor in [ScrollingParams.Anchor.center, .start, .end] {
            #expect(widths(1, context(anchor)) == [1000])
            #expect(widths(3, context(anchor)) == [200, 200, 200])
        }
    }

    @Test("Off, nothing stretches", arguments: 1...3)
    func off(count: Int) {
        for anchor in ScrollingParams.Anchor.allCases {
            #expect(
                widths(count, context(anchor, fills: false))
                    == Array(repeating: 200, count: count)
            )
        }
    }

    @Test("A row that is full keeps its set size")
    func fullRow() {
        var context = context(.follow)
        context.scrolling.slotSize = .points(400)
        #expect(widths(3, context) == [400, 400, 400])
    }

    @Test("Only a row that stays full at a smaller slot refuses a shrink")
    func holdsFull() {
        func holds(
            _ slot: CGFloat,
            _ anchor: ScrollingParams.Anchor = .follow,
            fills: Bool = true,
            floor: CGFloat? = nil
        ) -> Bool {
            var context = context(anchor, fills: fills)
            context.scrolling.slotSize = .points(slot)
            if let floor {
                context.sizeBounds[tiled[1]] = EffectiveSizeBound(
                    width: [
                        .init(asked: slot, answered: floor),
                        .init(asked: slot - 50, answered: floor),
                    ],
                    height: []
                )
            }
            return ScrollingLayout.holdsFull(tiled, in: context)
        }
        let short = holds(200)
        #expect(short)
        // Exactly full: a smaller slot draws this row again.
        let exact = holds(320)
        #expect(exact)
        let long = holds(400)
        #expect(!long)
        // One app's minimum overflows the row, which then follows.
        let pinned = holds(300, floor: 500)
        #expect(!pinned)
        let centered = holds(200, .center)
        #expect(!centered)
        let off = holds(200, fills: false)
        #expect(!off)
    }

    @Test("The others take what a window refuses")
    func refusal() {
        var context = context(.follow)
        context.sizeBounds[tiled[1]] = EffectiveSizeBound(
            width: [
                .init(asked: 200, answered: 200),
                .init(asked: 320, answered: 260),
            ],
            height: []
        )
        #expect(widths(3, context) == [350, 260, 350])
    }

    @Test("A window at its minimum grows into what the others refuse")
    func mixedBounds() {
        var context = context(.follow)
        func bound(_ range: [(CGFloat, CGFloat)]) -> EffectiveSizeBound {
            EffectiveSizeBound(
                width: range.map { .init(asked: $0.0, answered: $0.1) },
                height: []
            )
        }
        context.sizeBounds = [
            tiled[0]: bound([(200, 420), (320, 420)]),
            tiled[1]: bound([(320, 200), (400, 200)]),
            tiled[2]: bound([(320, 200), (400, 200)]),
        ]
        #expect(widths(3, context) == [560, 200, 200])
    }

    @Test("A full row that one answer made refuses no shrink")
    func singleAnswer() {
        var context = context(.follow)
        context.scrolling.slotSize = .points(400)
        context.sizeBounds[tiled[0]] = EffectiveSizeBound(
            width: [.init(asked: 400, answered: 160)],
            height: []
        )
        #expect(widths(3, context) == [160, 400, 400])
        let holds = ScrollingLayout.holdsFull(tiled, in: context)
        #expect(!holds)
    }

    @Test("A single shared column fills the screen")
    func singleColumn() {
        var context = context(.center)
        let label = ColumnID()
        context.sharedColumns = [tiled[0]: label, tiled[1]: label]
        let frames = ScrollingLayout().calculateGeometry(
            for: Array(tiled.prefix(2)),
            in: context
        )
        #expect(frames[tiled[0]]?.width == 1000)
        #expect(frames[tiled[0]]?.minY == 0)
        #expect(frames[tiled[1]]?.maxY == 800)
    }
}

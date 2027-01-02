import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// The Settings preview's stretched slot is the one the layout draws.
@Suite("Scrolling fill preview (#4619)")
struct ScrollFillPreviewTests {
    @Test(
        "filled answers what spans lays out",
        arguments: [(1, 200.0), (3, 200), (3, 330), (3, 400), (4, 245)]
    )
    func matchesSpans(count: Int, size: Double) {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1000, height: 600)
        )
        context.scrolling.anchor = .follow
        context.scrolling.fillWhenAlone = true
        let windows = (1...count).map { WindowID(UInt32($0)) }
        let (spans, _) = ScrollingLayout.spans(
            of: windows,
            size: size,
            along: 1000,
            gap: 10,
            context: context
        )
        let filled = ScrollingLayout.filled(
            size: size,
            count: count,
            along: 1000,
            gap: 10
        )
        #expect(spans.allSatisfy { abs($0 - filled) < 0.01 })
    }
}

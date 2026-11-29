import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A detached Full shelf floats evenly (#3723): with an outer
/// margin and a spanning plate the strip keeps that margin at
/// both ends of its length too. A flush shelf, a hugging plate
/// and Boxed keep the whole edge, and the reservation never moves.
@Suite("Full strip end inset (#3723)")
struct FullStripEndInsetTests {
    // Pinned (#531): every number below reasons from it.
    private let visible = CGRect(x: 0, y: 25, width: 1920, height: 1055)

    private func shelf(
        outer: CGFloat,
        fit: AppBarStyle.BackgroundFit = .full,
        style: AppBarStyle.BackgroundStyle = .plain
    ) -> KiwiShelf {
        var shelf = KiwiShelf()
        shelf.thickness = 32
        shelf.outerMargin = outer
        shelf.backgroundFit = fit
        shelf.backgroundStyle = style
        return shelf
    }

    private func strip(_ shelf: KiwiShelf, _ edge: AppBarEdge) -> CGRect {
        ShelfGeometry.strip(in: visible, edge: edge, shelf: shelf)
    }

    /// The strip's start and end along its edge's length.
    private func ends(_ rect: CGRect, _ edge: AppBarEdge) -> [CGFloat] {
        edge.isHorizontal ? [rect.minX, rect.maxX] : [rect.minY, rect.maxY]
    }

    private func visibleEnds(_ edge: AppBarEdge) -> [CGFloat] {
        ends(visible, edge)
    }

    @Test(
        "A margined Full strip keeps the margin at both ends",
        arguments: [AppBarEdge.top, .bottom, .left, .right]
    )
    func marginedFullIsInset(edge: AppBarEdge) {
        let full = strip(shelf(outer: 8), edge)
        let whole = visibleEnds(edge)
        #expect(ends(full, edge) == [whole[0] + 8, whole[1] - 8])
        // The depth axis is the margin's alone, as before.
        let hug = strip(shelf(outer: 8, fit: .hug), edge)
        #expect(
            edge.isHorizontal
                ? full.minY == hug.minY && full.height == hug.height
                : full.minX == hug.minX && full.width == hug.width
        )
        // Control: a hugging plate keeps the whole edge.
        #expect(ends(hug, edge) == whole)
    }

    @Test(
        "A flush Full strip runs edge to edge",
        arguments: [AppBarEdge.top, .bottom, .left, .right]
    )
    func flushFullSpans(edge: AppBarEdge) {
        #expect(ends(strip(shelf(outer: 0), edge), edge) == visibleEnds(edge))
        // Control: the same Full shelf with a margin is inset.
        #expect(
            ends(strip(shelf(outer: 1), edge), edge) != visibleEnds(edge)
        )
    }

    /// Boxed draws no plate, and its boxes already sit inside the
    /// strip's end pads, so a second inset would double the gap.
    @Test("Boxed keeps the whole edge under a margin")
    func boxedIsNotInsetTwice() {
        let boxed = shelf(outer: 8, style: .boxed)
        #expect(ends(strip(boxed, .top), .top) == visibleEnds(.top))
        // Control: the same shelf plain is inset.
        let plain = shelf(outer: 8)
        #expect(ends(strip(plain, .top), .top) != visibleEnds(.top))
    }

    /// The reservation is carved on the edge's own axis alone: the
    /// whole visible frame less outer margin plus thickness (40).
    @Test("The window area loses the edge's own depth alone")
    func reservationUnchanged() {
        let v = visible
        let expected: [AppBarEdge: CGRect] = [
            .top: CGRect(x: 0, y: 65, width: 1920, height: 1015),
            .bottom: CGRect(x: 0, y: 25, width: 1920, height: 1015),
            .left: CGRect(x: 40, y: 25, width: 1880, height: v.height),
            .right: CGRect(x: 0, y: 25, width: 1880, height: v.height),
        ]
        for edge in AppBarEdge.allCases {
            let full = ShelfGeometry.remainingFrame(
                in: visible,
                edges: [edge],
                shelf: shelf(outer: 8)
            )
            #expect(full == expected[edge], "\(edge)")
        }
    }

    @Test("A margin wider than half the edge leaves no negative strip")
    func oversizedMarginClamps() {
        let narrow = CGRect(x: 0, y: 0, width: 10, height: 100)
        let rect = ShelfGeometry.strip(
            in: narrow,
            edge: .top,
            shelf: shelf(outer: 8)
        )
        #expect(rect.width == 0)
        #expect(rect.midX == narrow.midX)
        let short = CGRect(x: 0, y: 0, width: 100, height: 10)
        let side = ShelfGeometry.strip(
            in: short,
            edge: .left,
            shelf: shelf(outer: 8)
        )
        #expect(side.height == 0)
        #expect(side.midY == short.midY)
    }
}

/// The live plan measures its strips through the same inset.
@MainActor
@Suite("Full strip end inset, live plan (#3723)")
struct FullStripEndInsetPlanTests {
    private func plan(fit: AppBarStyle.BackgroundFit) -> KiwiCore.ShelfPlan? {
        let core = makeTestCore()
        var settings = core.tiler.settings
        settings.kiwishelf.thickness = 32
        settings.kiwishelf.outerMargin = 8
        settings.kiwishelf.backgroundFit = fit
        settings.kiwishelf.backgroundStyle = .plain
        settings.spaceBarStyle.visibility = .always
        settings.spaceBarStyle.edge = .top
        let item = SpaceBarOverlay.Item(
            space: SpaceID("1"),
            spaceGlyph: .text("1", tinted: false),
            apps: [],
            active: true,
            after: .none
        )
        return core.shelfPlans(
            visible: CGRect(x: 0, y: 0, width: 1600, height: 1000),
            settings: settings,
            mode: .bsp,
            spaceItems: [item],
            app: nil,
            pocket: false,
            hover: [],
            drawn: { $0.drawnAtRest }
        ).first
    }

    @Test("A margined Full plan's strip is inset at both ends")
    func planStripIsInset() throws {
        let full = try #require(plan(fit: .full))
        #expect(full.strip.minX == 8)
        #expect(full.strip.maxX == CGFloat(1592))
        // Control: a hugging plate's plan spans the edge.
        let hug = try #require(plan(fit: .hug))
        #expect(hug.strip.minX == 0)
        #expect(hug.strip.maxX == 1600)
    }
}

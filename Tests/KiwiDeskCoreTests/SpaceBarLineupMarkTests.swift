import AppKit
import Testing

@testable import KiwiDeskCore

/// The lineup cell wears the current Space's indicator while a
/// lineup is current (#4230): the shape, colour and edge the bar's
/// settings name. Under Boxed it stands on an idle Space's box,
/// whichever lineup shows. The mark's width is
/// `HighlightWidthTests`', the glass box `SpaceBarLineupGlassTests`'.
@Suite("Space Bar lineup cell mark (#4230)")
@MainActor
struct SpaceBarLineupMarkTests {
    /// Reduce transparency pinned off (#660, #1374).
    init() { LiquidGlassGate.override = { false } }

    private static let current = SpaceBarLineup(
        name: "1",
        glyph: .text("1", tinted: true)
    )

    /// Sheen 0, so the flat stroke carries the colour.
    private static func look(
        _ indicator: SpaceBarStyle.ActiveIndicator = .outline,
        edge: AppBarEdge = .top,
        boxed: Bool = false
    ) -> SpaceBarLook {
        var look = SpaceBarLook()
        look.liquidGlass = false
        look.backgroundStyle = boxed ? .boxed : .plain
        look.activeIndicator = indicator
        look.edge = edge
        look.highlightColor = "#112233"
        look.hoverFillColor = "#445566"
        return look
    }

    private static func cell(
        _ lineup: SpaceBarLineup = current,
        _ look: SpaceBarLook = look()
    ) -> SpaceBarLineupView {
        let view = SpaceBarLineupView()
        let horizontal = look.edge.isHorizontal
        view.frame = CGRect(
            x: 0,
            y: 0,
            width: horizontal ? 44 : 40,
            height: horizontal ? 40 : 44
        )
        view.configure(lineup, horizontal: horizontal, style: look)
        view.layoutSubtreeIfNeeded()
        return view
    }

    private static let round: CACornerMask = [
        .layerMinXMinYCorner, .layerMaxXMinYCorner,
        .layerMinXMaxYCorner, .layerMaxXMaxYCorner,
    ]

    private static func same(_ drawn: CGColor?, _ hex: String) -> Bool {
        drawn == NSColor(kiwiHex: hex).cgColor
    }

    @Test("a current lineup is outlined in the highlight colour")
    func outline() {
        let look = Self.look()
        let view = Self.cell(Self.current, look)
        #expect(!view.accentClip.isHidden)
        #expect(view.accentClip.frame == view.bounds)
        #expect(Self.same(view.accent.layer?.borderColor, "#112233"))
        #expect(view.accent.layer?.backgroundColor == nil)
        // The ring rounds every corner, or its clip squares it.
        #expect(view.accentClip.layer?.maskedCorners == Self.round)
        let ring = BarAccent.outline(
            in: view.bounds,
            radius: SpaceBarItemView.boxRadius(
                look: look,
                depth: 40,
                size: view.bounds.size
            ),
            shelf: look.shelf
        )
        #expect(view.accent.frame == ring.frame)
        #expect(view.accent.layer?.cornerRadius == ring.radius)
    }

    @Test(
        "an edge mark sits on the window-facing side",
        arguments: [AppBarEdge.top, .bottom, .left, .right]
    )
    func edgeMark(edge: AppBarEdge) {
        let look = Self.look(.edgeMark, edge: edge)
        let view = Self.cell(Self.current, look)
        #expect(!view.accentClip.isHidden)
        #expect(view.accent.layer?.borderWidth == 0)
        #expect(Self.same(view.accent.layer?.backgroundColor, "#112233"))
        #expect(
            view.accent.frame
                == BarAccent.edgeMarkFrame(
                    in: view.bounds,
                    edge: edge,
                    thickness: look.edgeMarkThickness
                )
        )
    }

    @Test("the mark leaves with the lineup and comes back with one")
    func followsTheLineup() {
        let view = Self.cell(.none)
        #expect(view.accentClip.isHidden)
        let temporary = SpaceBarLineup(
            name: "2",
            glyph: .symbol("hourglass"),
            temporary: true
        )
        for (lineup, hidden) in [
            (Self.current, false), (SpaceBarLineup.none, true),
            (temporary, false),
        ] {
            view.configure(lineup, horizontal: true, style: Self.look())
            #expect(view.accentClip.isHidden == hidden)
        }
    }

    @Test("a hover fills beneath the mark, which stays")
    func keptUnderHover() throws {
        let view = Self.cell()
        view.setHovered(true)
        #expect(Self.same(view.layer?.backgroundColor, "#445566"))
        #expect(!view.accentClip.isHidden)
        #expect(Self.same(view.accent.layer?.borderColor, "#112233"))
        let order = view.subviews
        let fill = try #require(order.firstIndex(of: view.hoverFill))
        let mark = try #require(order.firstIndex(of: view.accentClip))
        #expect(fill < mark)
    }

    @Test(
        "solid Boxed gives it an idle Space's box, lineup or none",
        arguments: [true, false]
    )
    func boxedHasIdlePlate(current: Bool) {
        var look = Self.look(boxed: true)
        look.fillColor = "#665544"
        #expect(look.hasBox)
        let view = Self.cell(current ? Self.current : .none, look)
        #expect(Self.same(view.layer?.backgroundColor, "#665544"))
        #expect(view.accentClip.isHidden == !current)
        // No active fill: the mark is a stroke alone.
        #expect(view.accentClip.layer?.backgroundColor == nil)
        #expect(view.accent.layer?.backgroundColor == nil)
        view.setHovered(true)
        #expect(Self.same(view.layer?.backgroundColor, "#445566"))
    }

    @Test("Plain draws the cell no plate")
    func plainHasNoPlate() {
        for lineup in [Self.current, SpaceBarLineup.none] {
            let view = Self.cell(lineup)
            #expect(view.layer?.backgroundColor?.alpha == 0)
        }
    }
}

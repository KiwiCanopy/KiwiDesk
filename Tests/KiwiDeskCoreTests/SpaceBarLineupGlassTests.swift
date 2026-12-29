import AppKit
import Testing

@testable import KiwiDeskCore

/// Under Boxed glass the lineup cell stands on a glass box of its
/// own, as a Space does (#4230): beneath the cell, moving with it,
/// and there whether or not a lineup is current.
@Suite("Space Bar lineup cell glass box (#4230)", .serialized)
@MainActor
struct SpaceBarLineupGlassTests {
    init() { LiquidGlassGate.override = { false } }

    private static var platformGlass: Bool {
        if #available(macOS 26, *) { return true }
        return false
    }

    private static let current = SpaceBarLineup(
        name: "1",
        glyph: .text("1", tinted: true)
    )

    private static func look(
        _ shape: KiwiShelf.BackgroundStyle,
        glass: Bool
    ) -> SpaceBarLook {
        var look = SpaceBarLook()
        look.liquidGlass = glass
        look.backgroundStyle = shape
        look.fillColor = "#14201CB3"
        // A collapsing content, so a Space switch glides (#1683).
        look.inactiveContent = .count
        return look
    }

    private static func show(
        _ lineup: SpaceBarLineup?,
        spaces: Int = 2,
        active: Int = 1,
        _ shape: KiwiShelf.BackgroundStyle = .boxed,
        glass: Bool = true,
        on overlay: SpaceBarOverlay
    ) {
        overlay.show(
            items: (1...spaces).map {
                SpaceBarOverlay.Item(
                    space: SpaceID($0),
                    spaceGlyph: .text("\($0)", tinted: true),
                    apps: [],
                    active: $0 == active,
                    after: .none
                )
            },
            lineup: lineup,
            strip: CGRect(x: 0, y: 0, width: 900, height: 40),
            style: look(shape, glass: glass),
            stateMarkColors: StateMarkColors(
                sticky: "#ffffff",
                floating: "#ffffff",
                pocket: "#ffffff"
            )
        )
    }

    @Test(
        "the box fills the cell beneath it, lineup or none",
        arguments: [true, false]
    )
    func boxBeneathTheCell(isCurrent: Bool) throws {
        try #require(Self.platformGlass)
        let overlay = SpaceBarOverlay()
        Self.show(isCurrent ? Self.current : SpaceBarLineup.none, on: overlay)
        let box = try #require(overlay.lineupGlass)
        let host = try #require(GlassBox.host(of: box.glass))
        #expect(!host.isHidden)
        #expect(host.frame == overlay.lineupView.frame)
        #expect(overlay.lineupView.layer?.backgroundColor?.alpha == 0)
        let order = overlay.root.subviews
        let plate = try #require(order.firstIndex(of: host))
        let cell = try #require(order.firstIndex(of: overlay.lineupView))
        #expect(plate < cell)
        // A Space's own Fill and corners.
        let space = try #require(overlay.boxTints.first?.gradient)
        let tint = try #require(box.tint.gradient)
        #expect(space.colors?.isEmpty == false)
        #expect(tint.colors as? [CGColor] == space.colors as? [CGColor])
        #expect(tint.cornerRadius == space.cornerRadius)
    }

    @Test("the box moves with the cell and leaves with it")
    func followsTheCell() throws {
        try #require(Self.platformGlass)
        let overlay = SpaceBarOverlay()
        Self.show(Self.current, on: overlay)
        let glass = try #require(overlay.lineupGlass).glass
        let host = try #require(GlassBox.host(of: glass))
        let before = host.frame
        var moves: [(view: NSView, frame: CGRect, travels: Bool)] = []
        overlay.moveFrame = { view, frame, travels in
            moves.append((view, frame, travels))
            view.frame = frame
        }
        Self.show(Self.current, spaces: 4, on: overlay)
        let box = try #require(moves.last { $0.view === host })
        let cell = try #require(
            moves.last { $0.view === overlay.lineupView }
        )
        #expect(box.frame != before, "the fixture never moved the cell")
        #expect(box.frame == cell.frame)
        // A changed item set lands (#1683), the box with its cell.
        #expect(!cell.travels)
        #expect(!box.travels)
        #expect(overlay.lineupGlass?.glass === glass)
        Self.show(nil, spaces: 4, on: overlay)
        #expect(host.isHidden)
        Self.show(Self.current, spaces: 4, on: overlay)
        #expect(!host.isHidden)
    }

    @Test("on a switch that glides, the box glides with the cell")
    func glidesWithTheCell() throws {
        try #require(Self.platformGlass)
        let overlay = SpaceBarOverlay()
        Self.show(Self.current, on: overlay)
        let glass = try #require(overlay.lineupGlass).glass
        let host = try #require(GlassBox.host(of: glass))
        var travels: [ObjectIdentifier: Bool] = [:]
        overlay.moveFrame = { view, frame, glides in
            travels[ObjectIdentifier(view)] = glides
            view.frame = frame
        }
        Self.show(Self.current, active: 2, on: overlay)
        #expect(travels[ObjectIdentifier(overlay.lineupView)] == true)
        #expect(travels[ObjectIdentifier(host)] == true)
    }

    @Test("Plain glass gives the cell no box and drops the one it had")
    func plainHasNoBox() throws {
        try #require(Self.platformGlass)
        let overlay = SpaceBarOverlay()
        Self.show(Self.current, on: overlay)
        let glass = try #require(overlay.lineupGlass).glass
        let host = try #require(GlassBox.host(of: glass))
        Self.show(Self.current, .plain, on: overlay)
        #expect(overlay.lineupGlass == nil)
        #expect(host.superview == nil)
    }

    /// The cell and its glass share a frame, so as two boxes they
    /// spring out of the mark together.
    @Test(
        "a Boxed unfold moves the cell with its box",
        arguments: [true, false]
    )
    func spreadsAsABox(glass: Bool) throws {
        if glass { try #require(Self.platformGlass) }
        let overlay = SpaceBarOverlay()
        Self.show(Self.current, glass: glass, on: overlay)
        let (boxes, _) = BarMotion.spreadUnits(in: overlay.root)
        #expect(boxes.contains { $0 === overlay.lineupView })
        #expect((overlay.lineupGlass != nil) == glass)
        if let box = overlay.lineupGlass {
            let host = try #require(GlassBox.host(of: box.glass))
            #expect(boxes.contains { $0 === host })
        }
    }
}

import AppKit
import QuartzCore
import Testing

@testable import KiwiDeskCore

/// In a burst the page a press leaves is the one the last press
/// brought in, so the plate slide keeps it where nothing it was
/// drawn from changed. The panel is never ordered in.
@Suite("Plate slide page reuse (#1956)", .serialized)
@MainActor
struct SpaceSlidePageReuseTests {
    private static let screen = CGRect(
        x: 0,
        y: 0,
        width: 1000,
        height: 800
    )

    private final class Clock {
        var now: CFTimeInterval = 100
    }

    private func makeOverlay() -> SpaceSlideOverlay {
        let overlay = SpaceSlideOverlay()
        overlay.present = { _ in }
        overlay.dismiss = { _ in }
        overlay.reduceMotion = { false }
        overlay.icon = { _ in nil }
        return overlay
    }

    private func plates(
        _ id: UInt32,
        width: CGFloat = 400,
        pid: pid_t? = nil
    ) -> [SpaceSlidePlan.Plate] {
        [
            SpaceSlidePlan.Plate(
                id: WindowID(id),
                frame: CGRect(x: 10, y: 10, width: width, height: 300),
                iconPid: pid,
                pile: 0
            )
        ]
    }

    private func press(
        _ overlay: SpaceSlideOverlay,
        leaving: [SpaceSlidePlan.Plate],
        direction: CGFloat = 1,
        tint: GlassFill? = nil
    ) {
        _ = overlay.press(
            SpaceSlideOverlay.Press(
                display: DisplayID(1),
                screen: Self.screen,
                axis: .horizontal,
                direction: direction,
                outgoing: leaving,
                holes: [],
                space: SpaceID("2"),
                glass: false,
                tint: tint,
                frost: nil,
                pace: 1
            )
        )
    }

    /// The view at `offset` after one switch from window 1 to 2.
    private func afterOneSwitch(
        _ overlay: SpaceSlideOverlay,
        at offset: CGFloat = 1000
    ) throws -> NSView {
        press(overlay, leaving: plates(1))
        overlay.run(incoming: plates(2), holes: [])
        return try #require(overlay.play?.pages[offset]?.view)
    }

    @Test("the next press keeps the page the last one brought in")
    func burstKeepsThePage() throws {
        let overlay = makeOverlay()
        defer { overlay.end() }
        let page = try afterOneSwitch(overlay)
        press(overlay, leaving: plates(2))
        #expect(overlay.play?.pages[1000]?.view === page)
        #expect(page.superview === overlay.play?.strip)
    }

    @Test("a press back keeps both pages")
    func turnBackKeepsBoth() throws {
        let overlay = makeOverlay()
        defer { overlay.end() }
        let clock = Clock()
        overlay.clock = { clock.now }
        let first = try afterOneSwitch(overlay, at: 0)
        let second = try #require(overlay.play?.pages[1000]?.view)
        // Under way: a strip that has not moved yet needs no second page.
        clock.now = try #require(overlay.play?.motion.begin) + 0.1
        press(overlay, leaving: plates(2), direction: -1)
        overlay.run(incoming: plates(1), holes: [])
        #expect(overlay.play?.pages[0]?.view === first)
        #expect(overlay.play?.pages[1000]?.view === second)
    }

    @Test("windows that changed draw a new page in its place")
    func changedPlatesRedraw() throws {
        let overlay = makeOverlay()
        defer { overlay.end() }
        let page = try afterOneSwitch(overlay)
        press(overlay, leaving: plates(2, width: 500))
        let new = try #require(overlay.play?.pages[1000]?.view)
        #expect(new !== page)
        #expect(page.superview == nil)
        #expect(new.superview === overlay.play?.strip)
    }

    @Test("another Fill draws a new page")
    func changedGroundRedraws() throws {
        let overlay = makeOverlay()
        defer { overlay.end() }
        let page = try afterOneSwitch(overlay)
        press(overlay, leaving: plates(2), tint: GlassFill(hex: "#14201CB3"))
        #expect(overlay.play?.pages[1000]?.view !== page)
    }

    @Test("light turning dark draws a new page")
    func changedAppearanceRedraws() throws {
        let overlay = makeOverlay()
        defer { overlay.end() }
        press(overlay, leaving: plates(1))
        let panel = try #require(overlay.play?.panel)
        panel.appearance = NSAppearance(named: .aqua)
        overlay.run(incoming: plates(2), holes: [])
        let page = try #require(overlay.play?.pages[1000]?.view)
        panel.appearance = NSAppearance(named: .darkAqua)
        press(overlay, leaving: plates(2))
        #expect(overlay.play?.pages[1000]?.view !== page)
    }

    /// An app just launched has no icon yet; the next press may.
    @Test("an icon that turned up draws a new page")
    func lateIconRedraws() throws {
        let overlay = makeOverlay()
        defer { overlay.end() }
        press(overlay, leaving: plates(1))
        overlay.run(incoming: plates(2, pid: 7), holes: [])
        let page = try #require(overlay.play?.pages[1000]?.view)
        let image = NSImage(size: CGSize(width: 32, height: 32))
        overlay.icon = { _ in image }
        press(overlay, leaving: plates(2, pid: 7))
        #expect(overlay.play?.pages[1000]?.view !== page)
    }

    /// Plays share a panel, never a page.
    @Test("a play that ended leaves no page behind")
    func endedPlayKeepsNothing() throws {
        let overlay = makeOverlay()
        defer { overlay.end() }
        let page = try afterOneSwitch(overlay, at: 0)
        overlay.end()
        press(overlay, leaving: plates(1))
        #expect(overlay.play?.pages[0]?.view !== page)
    }
}

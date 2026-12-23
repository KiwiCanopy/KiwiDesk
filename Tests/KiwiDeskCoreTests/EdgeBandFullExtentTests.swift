import ApplicationServices
import CoreGraphics
import Foundation
import Testing
import os

@testable import KiwiDeskCore

/// A window filling its screen has no room to move clear of the
/// refusing edge, so its size goes clear first (#4224). The numbers
/// are the device trace's: a 1728 × 1117 screen under a 32 pt menu
/// bar, a 3 pt gap asking 6 pt less than the screen gives.
@Suite("A full-extent shrink is sized clear of the edge first (#4224)")
@MainActor
struct EdgeBandFullExtentTests {
    nonisolated private static let screen = CGRect(
        x: 0,
        y: 0,
        width: 1728,
        height: 1117
    )
    nonisolated private static let equal = screen.offsetBy(dx: -1728, dy: 0)
    private var band: EdgeBand {
        EdgeBand(screen: Self.screen, bottom: true, right: true)
    }

    /// An app answering as macOS did on the device: each axis of a
    /// shrink ending within the band of its screen is refused, a
    /// window hanging past the right edge takes no size (#2966), and
    /// a move behind the menu bar lands below it.
    private final class RefusingApp: Sendable {
        let frame: OSAllocatedUnfairLock<CGRect>
        /// Size writes on their own, outside a frame write.
        let sizedAhead = OSAllocatedUnfairLock(initialState: 0)
        let movedAhead = OSAllocatedUnfairLock(initialState: 0)
        /// Where the menu bar holds a window down.
        let top: CGFloat

        init(_ frame: CGRect, top: CGFloat = 32) {
            self.top = top
            self.frame = OSAllocatedUnfairLock(initialState: frame)
        }

        func setSize(_ size: CGSize) {
            frame.withLock { now in
                let screen =
                    now.midX < 0
                    ? EdgeBandFullExtentTests.equal
                    : EdgeBandFullExtentTests.screen
                let width =
                    now.maxX > screen.maxX - 19
                    && now.minX + size.width > screen.maxX - 25
                    && size.width < now.width
                let height =
                    now.maxY > screen.maxY - 19
                    && now.minY + size.height > screen.maxY - 25
                    && size.height < now.height
                guard now.maxX <= screen.maxX else { return }
                if !width { now.size.width = size.width }
                if !height { now.size.height = size.height }
            }
        }

        func setPosition(_ point: CGPoint) {
            frame.withLock {
                $0.origin = CGPoint(x: point.x, y: max(point.y, self.top))
            }
        }

        var writer: FrameWriter {
            FrameWriter(
                setFrame: { rect, _ in
                    self.setSize(rect.size)
                    self.setPosition(rect.origin)
                    self.setSize(rect.size)
                },
                setPosition: { point, _ in
                    self.movedAhead.withLock { $0 += 1 }
                    self.setPosition(point)
                },
                writeEUI: { _, _ in },
                frame: { _ in self.frame.withLock { $0 } },
                setSize: { size, _ in
                    self.sizedAhead.withLock { $0 += 1 }
                    self.setSize(size)
                }
            )
        }
    }

    /// One refused write of the device run.
    struct Shrink: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let from: CGRect
        let to: CGRect
    }

    nonisolated static let shrinks = [
        Shrink(
            testDescription: "height",
            from: CGRect(x: 0, y: 32, width: 864, height: 1085),
            to: CGRect(x: 3, y: 35, width: 860, height: 1079)
        ),
        Shrink(
            testDescription: "height, its lift held down by the menu bar",
            from: CGRect(x: 0, y: 47, width: 864, height: 1070),
            to: CGRect(x: 3, y: 50, width: 860, height: 1064)
        ),
        Shrink(
            testDescription: "width",
            from: CGRect(x: 0, y: 32, width: 1728, height: 543),
            to: CGRect(x: 3, y: 35, width: 1722, height: 539)
        ),
        Shrink(
            testDescription: "both axes",
            from: CGRect(x: 0, y: 32, width: 1728, height: 1085),
            to: CGRect(x: 3, y: 35, width: 1722, height: 1079)
        ),
        Shrink(
            testDescription: "height, moved clear on the right",
            from: CGRect(x: 864, y: 32, width: 864, height: 1085),
            to: CGRect(x: 868, y: 35, width: 857, height: 1079)
        ),
        Shrink(
            testDescription: "width, hanging past the right edge",
            from: CGRect(x: 3, y: 35, width: 1728, height: 543),
            to: CGRect(x: 3, y: 35, width: 1722, height: 539)
        ),
        Shrink(
            testDescription: "height, hanging past the bottom edge",
            from: CGRect(x: 3, y: 35, width: 860, height: 1085),
            to: CGRect(x: 3, y: 35, width: 860, height: 1079)
        ),
        Shrink(
            testDescription: "arriving from an equal screen",
            from: CGRect(x: -1000, y: 32, width: 800, height: 1085),
            to: CGRect(x: 100, y: 35, width: 794, height: 1079)
        ),
    ]

    private var element: AXUIElement {
        AXUIElementCreateApplication(getpid())
    }

    private func land(_ shrink: Shrink, band: EdgeBand?) -> CGRect {
        let app = RefusingApp(shrink.from)
        EdgeBandWrite.write(
            shrink.to,
            element,
            nearEdgeOf: band,
            writer: app.writer
        )
        return app.frame.withLock { $0 }
    }

    @Test("The shrink lands the asked frame", arguments: shrinks)
    func fullExtentShrinkLands(shrink: Shrink) {
        #expect(land(shrink, band: band) == shrink.to)
    }

    /// The control: without the band's write the app keeps a size.
    @Test("The plain write is refused", arguments: shrinks)
    func plainShrinkIsRefused(shrink: Shrink) {
        #expect(land(shrink, band: nil).size != shrink.to.size)
    }

    /// The reporter's log: a 1440 pt high screen, 1410 pt usable.
    @Test("The size ends clear of the band from the window's corner")
    func sizeEndsClear() {
        let tall = CGRect(x: 0, y: 0, width: 2560, height: 1440)
        let size = EdgeBandWrite.clearedSize(
            target: CGRect(x: 3, y: 33, width: 1274, height: 1404),
            current: CGRect(x: 0, y: 30, width: 1280, height: 1410),
            band: EdgeBand(screen: tall, bottom: true, right: true)
        )
        let clear = 1440 - EdgeBandWrite.band - 30
        #expect(size == CGSize(width: 1274, height: clear))
    }

    @Test("Nothing refused, no size ahead")
    func noSizeAheadWhereNoneIsOwed() {
        let size = { (target: CGRect, current: CGRect) in
            EdgeBandWrite.clearedSize(
                target: target,
                current: current,
                band: self.band
            )
        }
        let full = Self.shrinks[0].from
        #expect(size(full, full) == nil)
        // A grow into the band, a shrink ending above it, and one
        // too small to matter.
        #expect(size(full, full.insetBy(dx: 0, dy: 20)) == nil)
        let short = CGRect(x: 0, y: 32, width: 864, height: 900)
        #expect(size(short, full) == nil)
        let half = CGRect(x: 0, y: 32, width: 864, height: 1084.5)
        #expect(size(half, full) == nil)
        // An edge the band does not name (#2966).
        let unnamed = EdgeBandWrite.clearedSize(
            target: Self.shrinks[2].to,
            current: Self.shrinks[2].from,
            band: EdgeBand(screen: Self.screen, bottom: false, right: false)
        )
        #expect(unnamed == nil)
    }

    /// A window with room takes the move alone (#2894): a second
    /// size would redraw its content for nothing.
    @Test("A window with room to move is never sized ahead")
    func roomyWindowIsOnlyMoved() {
        let app = RefusingApp(CGRect(x: 16, y: 602, width: 700, height: 499))
        let slot = CGRect(x: 16, y: 606.5, width: 700, height: 494.5)
        EdgeBandWrite.write(
            slot,
            element,
            nearEdgeOf: band,
            writer: app.writer
        )
        #expect(app.frame.withLock { $0 } == slot)
        #expect(app.sizedAhead.withLock { $0 } == 0)
    }

    /// The spring's tail writes a shrink per frame, and each size
    /// ahead redraws the window: only the frame it rests on pays.
    @Test("A mid-flight frame is never sized ahead, the landing one is")
    func onlyTheLandingFrameIsSizedAhead() async throws {
        let shrink = Self.shrinks[0]
        let app = RefusingApp(shrink.from)
        let applier = FrameApplier()
        let element = element
        applier.elementProvider = { _ in element }
        applier.writer = app.writer
        applier.screenFrames = {
            [
                Self.screen,
                Self.screen.offsetBy(dx: 1728, dy: 1117),
            ]
        }
        let id = WindowID(1)
        applier.apply(id, shrink.to, write: .flight)
        try await settle(applier, id)
        #expect(app.sizedAhead.withLock { $0 } == 0)
        let flown = CGRect(x: 3, y: 35, width: 860, height: 1085)
        #expect(app.frame.withLock { $0 } == flown)
        applier.apply(id, shrink.to, write: .whole)
        try await settle(applier, id)
        #expect(app.sizedAhead.withLock { $0 } == 1)
        #expect(app.frame.withLock { $0 } == shrink.to)
    }

    @Test("A mid-flight frame is never brought on screen first")
    func flightIsNotBroughtOnScreen() {
        let hanging = CGRect(x: 3, y: 35, width: 1728, height: 543)
        var flight = band
        for landing in [false, true] {
            flight.landing = landing
            let app = RefusingApp(hanging)
            EdgeBandWrite.write(
                CGRect(x: 3, y: 35, width: 1722, height: 539),
                element,
                nearEdgeOf: flight,
                writer: app.writer
            )
            #expect(app.movedAhead.withLock { $0 } == (landing ? 1 : 0))
        }
    }

    private func settle(_ applier: FrameApplier, _ id: WindowID) async throws {
        // A generous guard, never a tight deadline (#344).
        for _ in 0..<500 where applier.inFlight.isBusy(id) {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test("A landing frame merged over a mid-flight one keeps its size ahead")
    func mergeKeepsTheLanding() {
        var flight = band
        flight.landing = false
        let to = Self.shrinks[0].to
        let landed = EdgeBandWrite.mergedBand(
            newer: band,
            waiting: flight,
            frame: to
        )
        #expect(landed?.landing == true)
    }

    /// Under a screen's top the menu bar would hold a lifted window
    /// down in the band.
    @Test("A lift keeps the clearance under the screen's top")
    func liftKeepsTheTopClearance() {
        let lift = { (height: CGFloat) in
            EdgeBandWrite.liftedOrigin(
                target: CGRect(x: 0, y: 100, width: 864, height: 1010),
                current: CGRect(
                    x: 0,
                    y: Self.screen.maxY - height,
                    width: 864,
                    height: height
                ),
                band: self.band
            )
        }
        let tallest =
            Self.screen.height - EdgeBandWrite.band
            - EdgeBandWrite.topClearance
        #expect(lift(tallest)?.y == EdgeBandWrite.topClearance)
        #expect(lift(tallest + 1) == nil)
    }

    /// A menu bar taller than the clearance holds a lifted window
    /// down, and its size is judged from where it really stands.
    @Test("A size owed after a held-down lift clears both axes")
    func heldDownLiftIsSizedClear() {
        let from = CGRect(x: 0, y: 97, width: 1728, height: 1020)
        let to = CGRect(x: 3, y: 100, width: 1722, height: 1014)
        let app = RefusingApp(from, top: 90)
        EdgeBandWrite.write(
            to,
            element,
            nearEdgeOf: band,
            writer: app.writer
        )
        #expect(app.sizedAhead.withLock { $0 } == 1)
        #expect(app.frame.withLock { $0 } == to)
    }

    /// A floating keyboard resize sizes through its own write.
    @Test("A size-led resize of a full-height window lands")
    func sizeLedShrinkLands() {
        let shrink = Self.shrinks[0]
        let app = RefusingApp(shrink.from)
        SizeLedWrite.Lead(anchor: shrink.from, screens: [Self.screen])
            .write(shrink.to, element, true, band, app.writer)
        #expect(app.frame.withLock { $0 } == shrink.to)
    }
}

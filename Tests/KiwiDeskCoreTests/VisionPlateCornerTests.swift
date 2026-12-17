import AppKit
import Testing

@testable import KiwiDeskCore

/// macOS's window-sharing picker offers no window under a panel
/// over the whole screen unless the panel is a child window, so the
/// plate hangs off a clear corner panel and is ordered through it.
@Suite("KiwiVision plate corner", .serialized)
@MainActor
struct VisionPlateCornerTests {
    private let frame = CGRect(x: -9_000, y: -9_000, width: 60, height: 40)

    @Test("The plate is a child of a clear corner of its screen")
    func plateIsTheCornersChild() throws {
        let plate = AppKitVisionPlate()
        plate.update(frame: frame, dim: 0.5, blur: false)
        let panel = try #require(plate.windows().plate)
        let corner = try #require(plate.windows().corner)
        #expect(panel.parent === corner)
        #expect(!corner.isOpaque)
        #expect(corner.backgroundColor == .clear)
        #expect(!corner.hasShadow)
        #expect(corner.ignoresMouseEvents)
        #expect(corner.collectionBehavior == panel.collectionBehavior)
        #expect(corner.collectionBehavior.contains(.canJoinAllSpaces))
        #expect(corner.frame.size == AppKitVisionPlate.cornerSize)
        #expect(corner.frame.origin == frame.origin)
    }

    /// Moving a parent moves its child, so the panel's own frame
    /// must win.
    @Test("A screen change moves both, the plate to its whole screen")
    func bothFollowTheScreen() throws {
        let plate = AppKitVisionPlate()
        let target = makeTarget()
        defer { target.orderOut(nil) }
        plate.update(frame: frame, dim: 0.5, blur: false)
        plate.order(below: CGWindowID(target.windowNumber))
        plate.show(reduceMotion: true)
        let next = CGRect(x: -8_000, y: -8_500, width: 80, height: 50)
        plate.update(frame: next, dim: 0.5, blur: false)
        #expect(plate.windows().plate?.frame == next)
        #expect(plate.windows().corner?.frame.origin == next.origin)
        plate.hide(reduceMotion: true)
    }

    @Test("Orders and the order-out move the plate with its corner")
    func ordersMoveThePair() async throws {
        let back = makeTarget()
        defer { back.orderOut(nil) }
        let front = makeTarget()
        defer { front.orderOut(nil) }
        let plate = AppKitVisionPlate()
        plate.update(frame: frame, dim: 0.5, blur: false)
        let panel = try #require(plate.windows().plate)
        let corner = try #require(plate.windows().corner)
        plate.order(below: CGWindowID(front.windowNumber))
        plate.show(reduceMotion: true)
        // A panel has its number only once it has been ordered in.
        let names = [
            back.windowNumber: "back",
            front.windowNumber: "front",
            panel.windowNumber: "plate",
            corner.windowNumber: "corner",
        ]
        await expectStack(["front", "plate", "corner", "back"], names)
        plate.order(below: CGWindowID(back.windowNumber))
        await expectStack(["front", "back", "plate", "corner"], names)
        plate.order(above: CGWindowID(front.windowNumber))
        await expectStack(["plate", "corner", "front", "back"], names)

        plate.hide(reduceMotion: true)
        await expectStack(["front", "back"], names)
        #expect(panel.parent === corner)

        plate.order(below: CGWindowID(front.windowNumber))
        plate.show(reduceMotion: true)
        await expectStack(["front", "plate", "corner", "back"], names)
        #expect(panel.parent === corner)

        // In from off the screen above a window a lens holds.
        plate.hide(reduceMotion: true)
        await expectStack(["front", "back"], names)
        plate.order(above: CGWindowID(front.windowNumber))
        plate.show(reduceMotion: true)
        await expectStack(["plate", "corner", "front", "back"], names)
        plate.hide(reduceMotion: true)
    }

    @Test("A plate dropped while shown takes both off the screen")
    func dropTakesBoth() async throws {
        let target = makeTarget()
        defer { target.orderOut(nil) }
        var plate: AppKitVisionPlate? = AppKitVisionPlate()
        plate?.update(frame: frame, dim: 0.5, blur: false)
        plate?.order(below: CGWindowID(target.windowNumber))
        plate?.show(reduceMotion: true)
        let names = [
            target.windowNumber: "target",
            try #require(plate?.windows().plate).windowNumber: "plate",
            try #require(plate?.windows().corner).windowNumber: "corner",
        ]
        await expectStack(["target", "plate", "corner"], names)
        plate = nil
        await expectStack(["target"], names)
    }

    /// WindowServer applies an order after the run loop turns, and
    /// the fade-out's end arrives on the main queue, which a nested
    /// run loop never drains: so the wait suspends, within a
    /// generous bound.
    private func expectStack(
        _ expected: [String],
        _ names: [Int: String],
        _ location: SourceLocation = #_sourceLocation
    ) async {
        var stack: [String] = []
        for _ in 0..<600 {
            let info =
                CGWindowListCopyWindowInfo(
                    .optionOnScreenOnly,
                    kCGNullWindowID
                ) as? [[String: Any]] ?? []
            stack = info.compactMap {
                ($0[kCGWindowNumber as String] as? Int)
                    .flatMap { names[$0] }
            }
            if stack == expected { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
        #expect(stack == expected, sourceLocation: location)
    }

    private func makeTarget() -> NSPanel {
        let target = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        target.isReleasedWhenClosed = false
        target.orderFrontRegardless()
        return target
    }
}

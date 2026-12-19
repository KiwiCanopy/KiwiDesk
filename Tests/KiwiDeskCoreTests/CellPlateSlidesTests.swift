import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A plate's relayout slide rides the windows' spring, so it lands
/// with the windows of its pass (#4069).
@MainActor
struct CellPlateSlidesTests {
    private let plate = WindowID(7)
    private let from = CGRect(x: 869, y: 586, width: 300, height: 482)
    private let to = CGRect(x: 949, y: 586, width: 220, height: 482)
    private let dt = 1.0 / 60.0

    @Test("The engine's windows ride the one window spring")
    func engineSpringIsShared() {
        let engine = AnimationEngine()
        for ms in [120, 200, 450] {
            engine.durationMS = ms
            #expect(engine.windowSpring == Spring.window(durationMS: ms))
        }
    }

    @Test("A plate slides frame for frame with a window")
    func landsWithTheWindow() {
        let spring = Spring.window(durationMS: 200)
        var slides = CellPlateSlides()
        slides.slide(plate, from: from, to: to, spring: spring)
        var window = FrameAnimation(from: from, to: to, spring: spring)
        var ticks = 0
        var windowLanded = false
        while !windowLanded {
            ticks += 1
            windowLanded = window.step(dt: dt)
            let frames = slides.step(dt: dt)
            #expect(frames.count == 1)
            #expect(frames.first?.1 == window.frame)
            #expect(slides.isEmpty == windowLanded)
            if ticks > 600 { break }
        }
        #expect(windowLanded)
        #expect(ticks < 60)
    }

    @Test("A slide in flight retargets as a window does")
    func retargetKeepsVelocity() {
        let spring = Spring.window(durationMS: 200)
        let next = CGRect(x: 1000, y: 586, width: 169, height: 482)
        var slides = CellPlateSlides()
        slides.slide(plate, from: from, to: to, spring: spring)
        var window = FrameAnimation(from: from, to: to, spring: spring)
        for _ in 0..<4 {
            _ = window.step(dt: dt)
            _ = slides.step(dt: dt)
        }
        slides.slide(plate, from: .zero, to: next, spring: spring)
        window.retarget(to: next, sizing: window.sizing)
        for _ in 0..<4 {
            _ = window.step(dt: dt)
            #expect(slides.step(dt: dt).first?.1 == window.frame)
        }
    }

    @Test("A cancelled slide stops")
    func cancelStops() {
        var slides = CellPlateSlides()
        let spring = Spring.window(durationMS: 200)
        slides.slide(plate, from: from, to: to, spring: spring)
        slides.cancel(plate)
        #expect(slides.isEmpty)
        #expect(slides.step(dt: dt).isEmpty)
    }
}

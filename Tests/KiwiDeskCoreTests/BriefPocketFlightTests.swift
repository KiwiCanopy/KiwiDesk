import AppKit
import Testing

@testable import KiwiDeskCore

/// The brief pocket's plate flies on Core Animation, keyed through
/// the frames `BriefPocketPlan` gives, at the pocket end's corner
/// radius, and a tick writes nothing to it (#4016): the per-frame
/// resize, move and rounding cost the main thread most of a play.
@Suite("Brief pocket flight frames (#4016)")
struct BriefPocketFlightFramesTests {
    private let window = CGRect(x: 100, y: 120, width: 600, height: 400)
    private let pocket = CGRect(x: 20, y: 20, width: 40, height: 40)
    /// A screen off the primary's origin, as a second screen is.
    private let origin = CGPoint(x: 1440, y: -300)

    @Test(
        "each frame is the plan's at its own moment",
        arguments: [
            BriefPocketPlan.Direction.into, BriefPocketPlan.Direction.outOf,
        ]
    )
    func framesFollowThePlan(direction: BriefPocketPlan.Direction) {
        let timeline = BriefPocketPlan.timeline(direction, flight: 0.3)
        let frames = BriefPocketPlan.flightFrames(
            direction: direction,
            window: window,
            pocket: pocket,
            timeline: timeline,
            in: origin
        )
        let span = timeline.flightEnd - timeline.flightBegin
        #expect(frames.count == Int((span * 60).rounded(.up)) + 1)
        for (step, frame) in frames.enumerated() {
            let t =
                timeline.flightBegin
                + span * Double(step) / Double(frames.count - 1)
            #expect(
                frame
                    == BriefPocketPlan.plateFrame(
                        at: t,
                        direction: direction,
                        window: window,
                        pocket: pocket,
                        timeline: timeline
                    ).offsetBy(dx: -origin.x, dy: -origin.y)
            )
        }
    }
}

/// A plate handed its flight: keyed, not placed.
/// Main-actor spend: one small window per test.
@Suite(
    "Brief pocket plate flies on Core Animation (#4016)",
    .serialized,
    .enabled(if: AppBarStyle.glassAvailable)
)
@MainActor
struct BriefPocketPlateFlightTests {
    private let frames = BriefPocketPlan.flightFrames(
        direction: .into,
        window: CGRect(x: 40, y: 30, width: 300, height: 200),
        pocket: CGRect(x: 10, y: 10, width: 40, height: 40),
        timeline: BriefPocketPlan.timeline(.into, flight: 0.3),
        in: .zero
    )

    private func rig(
        _ ground: SwitchPlateView.Ground
    ) -> (NSWindow, SwitchPlateView) {
        let window = NSWindow(
            contentRect: CGRect(x: 200, y: 300, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let root = AppBarOverlay.FlippedView(
            frame: CGRect(x: 0, y: 0, width: 400, height: 300)
        )
        root.wantsLayer = true
        window.contentView = root
        window.orderFrontRegardless()
        let plate = SwitchPlateView(
            ground,
            image: NSImage(size: NSSize(width: 16, height: 16))
        )
        root.addSubview(plate)
        return (window, plate)
    }

    private func fly(
        _ plate: SwitchPlateView,
        reduceMotion: Bool = false
    ) -> Bool {
        plate.fly(
            through: frames,
            iconSides: frames.map(BriefPocketPlan.iconSide(on:)),
            clock: CACurrentMediaTime,
            delay: 0,
            duration: 0.3,
            cornerRadius: 16,
            host: NSAppearance(named: .darkAqua)!,
            reduceMotion: reduceMotion
        ) != nil
    }

    private func values(
        _ layer: CALayer?,
        _ key: String
    ) throws -> [NSValue] {
        let animation = try #require(
            layer?.animation(forKey: key) as? CAKeyframeAnimation
        )
        return try #require(animation.values as? [NSValue])
    }

    @Test("a glass plate keys every frame and lands at the last")
    func glassKeysTheFlight() throws {
        let (window, plate) = rig(
            .init(glass: true, tint: GlassFill(hex: "#14201CB3"), frost: nil)
        )
        defer { window.close() }
        #expect(fly(plate))
        #expect(plate.frame == frames.last)
        let bounds = try values(plate.layer, "bounds").map(\.rectValue)
        #expect(bounds.map(\.size) == frames.map(\.size))
        let origins = try values(plate.layer, "position").map(\.pointValue)
        #expect(origins == frames.map(\.origin))
        let glass = try #require(plate.glass?.layer)
        #expect(glass.animation(forKey: BarMotion.followKey) != nil)
        let icon = try #require(
            plate.subviews.lazy.flatMap(Self.tree)
                .first { $0 is NSImageView }?.layer
        )
        let sides = frames.map(BriefPocketPlan.iconSide(on:))
        #expect(icon.animation(forKey: "bounds") == nil)
        #expect(icon.bounds.width == sides.max())
        let scales = try values(icon, "transform.scale")
            .compactMap { ($0 as? NSNumber)?.doubleValue }
        #expect(
            zip(scales, sides).allSatisfy {
                abs(CGFloat($0) * icon.bounds.width - $1) < 1e-6
            } && scales.count == sides.count
        )
        let iconOrigins = try values(icon, "position").map(\.pointValue)
        #expect(
            iconOrigins
                == zip(frames, sides).map {
                    SwitchPlateView.iconFrame(side: $1, in: $0.size).origin
                }
        )
        for path in SwitchPlateView.iconKeyPaths {
            let held = try #require(icon.animation(forKey: path))
            #expect(held.fillMode == .both && !held.isRemovedOnCompletion)
        }
        plate.place(
            frames[0],
            cornerRadius: 16,
            iconSide: sides[0],
            host: NSAppearance(named: .darkAqua)!
        )
        #expect(icon.animationKeys() ?? [] == [])
    }

    @Test("the material keys nothing and is placed each frame")
    func materialDoesNotFly() throws {
        var shelf = KiwiShelf()
        shelf.fillColor = "#14201CB3"
        let frost = try #require(shelf.frostFill(opaque: false))
        let (window, plate) = rig(
            .init(glass: false, tint: nil, frost: frost)
        )
        defer { window.close() }
        #expect(!fly(plate))
        #expect(plate.layer?.animationKeys() ?? [] == [])
    }

    @Test("under Reduce Motion the plate keys nothing")
    func reducedDoesNotFly() throws {
        let (window, plate) = rig(
            .init(glass: true, tint: GlassFill(hex: "#14201CB3"), frost: nil)
        )
        defer { window.close() }
        #expect(!fly(plate, reduceMotion: true))
        #expect(plate.layer?.animationKeys() ?? [] == [])
        #expect(
            plate.glass?.layer?.animation(forKey: BarMotion.followKey)
                == nil
        )
    }

    private static func tree(_ view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(tree)
    }
}

import SwiftUI

extension LookPatternPen {
    func kiwiOS09() {
        WinkingKiwi(pen: self).draw()
    }

    /// The light ground of the look picker's card: blue at the top,
    /// where a light bar stands out on it.
    func daylight() {
        let ground = Path(CGRect(origin: .zero, size: size))
        context.fill(ground, with: .color(Color(kiwiHex: inks.day)))
        context.fill(
            ground,
            with: .linearGradient(
                Gradient(colors: [accent.opacity(0.42), accent.opacity(0.12)]),
                startPoint: .zero,
                endPoint: at(0.3, 0.8)
            )
        )
    }
}

/// KiwiOS 09's picture (#3927, owner 2026-12-18): a kiwi slice with a
/// winking face, flat in two pale blues that swap on a slanted line.
/// Lengths are shares of its radius, angles in radians.
struct WinkingKiwi {
    /// The slice's size and its half-axes, read by everything in it.
    static let shape = (size: 1.0, wide: 1.0, high: 1.0)
    static let place = UnitPoint(x: 0.72, y: 0.65)
    static let tilt = -0.12
    /// The line's lean from upright.
    static let slant = 0.3
    /// The focus colour the palette below was mixed for.
    static let mixedFor = "#0A84FF"

    let context: GraphicsContext
    let size: CGSize
    let centre: CGPoint
    let r: CGFloat
    private let blue: Color
    private let pale: Color
    private let line: Color
    private let seed: Color
    private let eggs: Bool

    init(pen: LookPatternPen) {
        eggs = pen.eggs
        context = pen.context
        size = pen.size
        centre = pen.at(Self.place.x, Self.place.y)
        // A portrait screen takes it from the width, so the face stays
        // on it.
        r = min(size.height, size.width * 0.75) * 0.52 * Self.shape.size
        let turn = Self.turn(pen.inks)
        blue = turn.color(224, 235, 255)
        pale = turn.color(250, 252, 255)
        line = turn.color(176, 195, 239)
        seed = turn.color(185, 202, 242)
    }

    private static func turn(_ inks: LookGroundInks) -> LookAccentTurn {
        LookAccentTurn(from: mixedFor, to: inks.accent)
    }

    /// The tone round the focused window.
    static func quiet(_ inks: LookGroundInks) -> String {
        turn(inks).hex(224, 235, 255)
    }

    func draw() {
        let all = Path(CGRect(origin: .zero, size: size))
        // The left colours whole and the right ones over them, so no
        // gap shows along the line.
        context.fill(all, with: .color(blue))
        context.fill(slice, with: .color(pale))
        var right = context
        right.clip(to: rightOfLine)
        right.fill(all, with: .color(pale))
        right.fill(slice, with: .color(blue))
        context.stroke(slice, with: .color(line), lineWidth: r * 0.08)
        for seed in seeds { context.fill(seed, with: .color(self.seed)) }
        if eggs { cutSeed() }
        face()
    }

    private var slice: Path {
        let (_, wide, high) = Self.shape
        return Path(
            ellipseIn: CGRect(
                x: -r * wide,
                y: -r * high,
                width: 2 * r * wide,
                height: 2 * r * high
            )
        )
        .applying(upright.rotated(by: Self.tilt))
    }

    private var upright: CGAffineTransform {
        CGAffineTransform(translationX: centre.x, y: centre.y)
    }

    private var rightOfLine: Path {
        let far = size.width + size.height
        return Path(CGRect(x: 0, y: -far, width: far * 2, height: far * 2))
            .applying(upright.rotated(by: Self.slant))
    }

    private func face() {
        var face = context
        face.translateBy(x: centre.x, y: centre.y)
        face.rotate(by: .radians(Self.tilt))
        let eye = CGAffineTransform(translationX: -r * 0.27, y: -r * 0.16)
            .rotated(by: -.pi / 2 + Self.tilt)
        face.fill(
            KiwiSeed.path(r * 0.125, r * 0.062).applying(eye),
            with: .color(line)
        )
        func arc(
            _ x: CGFloat,
            _ y: CGFloat,
            radius: CGFloat,
            from start: Double,
            to end: Double,
            width: CGFloat
        ) {
            var path = Path()
            path.addArc(
                center: CGPoint(x: r * x, y: r * y),
                radius: r * radius,
                startAngle: .radians(start * .pi),
                endAngle: .radians(end * .pi),
                clockwise: false
            )
            face.stroke(
                path,
                with: .color(line),
                style: StrokeStyle(lineWidth: r * width, lineCap: .round)
            )
        }
        arc(0.28, -0.1, radius: 0.12, from: 1.12, to: 1.88, width: 0.065)
        arc(0.03, -0.02, radius: 0.4, from: 0.17, to: 0.778, width: 0.075)
    }
}

/// The seeds: a ring inside the rim, a little uneven.
extension WinkingKiwi {
    /// Each seed's angle on the slice, its distance from the middle,
    /// its lean and its size. The ring is turned so that the lowest
    /// seed stays whole at the bottom edge and none meets the line.
    private static let ring: [(Double, Double, Double, Double)] = [
        (0.193, 0.727, -0.000, 0.94), (0.576, 0.773, -0.056, 1.03),
        (0.964, 0.736, 0.037, 0.93), (1.332, 0.772, -0.050, 1.02),
        (1.768, 0.727, 0.062, 0.92), (2.137, 0.776, 0.011, 1.02),
        (2.532, 0.736, 0.062, 0.97), (2.951, 0.771, 0.069, 1.05),
        (3.351, 0.730, 0.008, 0.96), (3.698, 0.775, -0.020, 1.04),
        (4.142, 0.732, -0.037, 0.94), (4.498, 0.777, 0.024, 1.00),
        (4.879, 0.728, 0.019, 0.92), (5.319, 0.778, -0.006, 1.06),
        (5.651, 0.727, 0.024, 0.92), (6.083, 0.772, -0.055, 1.02),
    ]

    /// The ones on the screen; one the edge leaves a mere tip of is
    /// left out.
    var seeds: [Path] { Self.ring.compactMap { placed($0)?.path } }

    /// A seed's outline and its frame: x along it toward its round end.
    private func placed(
        _ seed: (Double, Double, Double, Double)
    ) -> (path: Path, frame: CGAffineTransform, length: CGFloat)? {
        let (angle, away, lean, scale) = seed
        let (_, wide, high) = Self.shape
        let at = CGPoint(
            x: cos(angle) * wide * away * r,
            y: sin(angle) * high * away * r
        )
        .applying(upright.rotated(by: Self.tilt))
        let length = r * 0.070 * scale
        let spare = length * 0.25
        guard at.x < size.width + spare, at.y < size.height + spare
        else { return nil }
        let outward = atan2(at.y - centre.y, at.x - centre.x)
        let frame = CGAffineTransform(translationX: at.x, y: at.y)
            .rotated(by: outward + lean)
        let path = KiwiSeed.path(length, r * 0.039 * scale)
            .applying(frame)
        return (path, frame, length)
    }

    /// The seed beside the wink that holds the egg (owner,
    /// 2026-12-19).
    static let eggSeed = 14

    /// The egg: that seed cut into the app icon's three panes, a gap
    /// along it through its middle and one from there to its side,
    /// in the band it stands on.
    private func cutSeed() {
        guard let seed = placed(Self.ring[Self.eggSeed]) else { return }
        let gap = r * 0.0043
        let middle = seed.length * KiwiSeed.middle
        let far = seed.length * 2
        var cuts = Path()
        cuts.addRect(
            CGRect(x: -far, y: -gap / 2, width: far * 2, height: gap)
        )
        cuts.addRect(
            CGRect(x: middle - gap / 2, y: 0, width: gap, height: far)
        )
        let anchor = CGPoint.zero.applying(seed.frame)
        let band = rightOfLine.contains(anchor) ? blue : pale
        // A hair past the outline, so no seed ink rims the gaps.
        let hair = StrokeStyle(lineWidth: r * 0.0034)
        let clip = seed.path.union(seed.path.strokedPath(hair))
        var cut = context
        cut.clip(to: clip)
        cut.fill(cuts.applying(seed.frame), with: .color(band))
    }
}

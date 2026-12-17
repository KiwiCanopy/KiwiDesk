import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The shipped looks' backgrounds in clear colours (#3925): no accent
/// over bare grey, Sakura's violet sky, Glass's cool sheets, and
/// Taskbar's trails apart and fading into the sky. On the main actor
/// it draws one full-size Taskbar and a few small pictures.
@Suite("Look pattern colours")
@MainActor
struct LookPatternColorTests {
    private static func inks(_ name: String) throws -> LookGroundInks {
        let look = try #require(
            LookCatalog.bundled(sizes: [CGSize(width: 1512, height: 982)])
                .first { $0.name == name }
        )
        return LookGroundInks(look.painted(over: TilingSettings()))
    }

    private static func withPen<T>(
        _ name: String,
        _ size: CGSize,
        stage: LookGround.Stage = .wallpaper,
        _ read: @escaping (LookPatternPen) throws -> T
    ) throws -> T {
        let inks = try inks(name)
        var result: Result<T, Error>?
        let view = Canvas { context, _ in
            result = Result {
                try read(
                    LookPatternPen(
                        context: context,
                        size: size,
                        inks: inks,
                        stage: stage
                    )
                )
            }
        }
        _ = try LookRingProbe.bitmap(
            view.frame(width: 8, height: 8),
            scale: 1
        )
        return try #require(result).get()
    }

    private static let canvases = [
        CGSize(width: 160, height: 100), CGSize(width: 160, height: 72),
        CGSize(width: 1728, height: 1117), CGSize(width: 3008, height: 1692),
        CGSize(width: 1117, height: 1728), CGSize(width: 3440, height: 1440),
    ]

    @Test("a grey ground takes the ink's hue and a coloured one stays")
    func greyGroundsAreTinted() throws {
        var tinted: Set<String> = []
        for name in LookCatalog.bundledNames {
            let inks = try Self.inks(name)
            let own = try #require(HexColor.saturation(inks.base))
            // What each ink is laid over shows at a share of none.
            for soil in [inks.litHex(0), inks.duskHex(0), inks.coolHex(0)] {
                #expect((soil != inks.base) == (own < 0.1), "\(name)")
            }
            if inks.litHex(0) != inks.base { tinted.insert(name) }
        }
        #expect(tinted.isSuperset(of: ["Taskbar", "Sakura", "Pill"]))
        #expect(tinted.isDisjoint(with: ["Glass", "Tiler"]))
    }

    @Test("no Taskbar trail touches another or leaves the top")
    func trailsStandApart() throws {
        for size in Self.canvases {
            let trails = try Self.withPen("Taskbar", size) { $0.trails() }
            #expect(trails.count >= 18)
            for (index, one) in trails.enumerated() {
                #expect(one.tail.y > one.thick, "\(size)")
                for other in trails.dropFirst(index + 1)
                where one.span.overlaps(other.span) {
                    let gap =
                        abs(one.tail.y - other.tail.y)
                        - (one.thick + other.thick) / 2
                    let least = 2 * max(one.thick, other.thick)
                    #expect(gap >= least, "\(size): \(one) \(other)")
                }
            }
        }
    }

    /// A fade to `.clear` is one to black: its middle drew darker
    /// than the sky it crosses.
    @Test("no Taskbar trail darkens the sky it fades into")
    func trailsFadeIntoTheSky() throws {
        let size = CGSize(width: 1728, height: 1117)
        let trails = try Self.withPen("Taskbar", size) { $0.trails() }
        let inks = try Self.inks("Taskbar")
        let image = try LookRingProbe.bitmap(
            Canvas { context, size in
                LookPattern.taskbar.draw(
                    with: LookPatternPen(
                        context: context,
                        size: size,
                        inks: inks,
                        stage: .wallpaper
                    )
                )
            }
            .frame(width: size.width, height: size.height),
            scale: 1
        )
        var read = 0
        for trail in trails where trail.thick >= 3 {
            for share in [0.15, 0.3, 0.5] {
                let x = Int(trail.tail.x + trail.length * share)
                guard (0..<image.pixelsWide).contains(x) else { continue }
                let y = Int(trail.tail.y)
                let out = Int(trail.thick) + 2
                let on = try #require(
                    ColorVision.luma(LookRingProbe.hex(image, x, y))
                )
                let sky = try #require(
                    ColorVision.luma(LookRingProbe.hex(image, x, y - out))
                )
                #expect(on > sky - 0.01, "\(trail) at \(share)")
                read += 1
            }
        }
        #expect(read > 10)
    }

    /// The tone beside the window turns with the sky behind it.
    @Test("Sakura's sky is violet, and so is its quiet tone")
    func sakuraIsViolet() throws {
        let inks = try Self.inks("Sakura")
        let image = try LookRingProbe.bitmap(
            Canvas { context, size in
                LookPattern.sakura.draw(
                    with: LookPatternPen(
                        context: context,
                        size: size,
                        inks: inks,
                        stage: .wallpaper
                    )
                )
            }
            .frame(width: 320, height: 200),
            scale: 1
        )
        let sky = LookRingProbe.hex(image, 150, 2)
        for tone in [sky, LookPattern.sakura.quiet(inks)] {
            let c = try #require(HexColor.parse(tone))
            #expect(c.red > c.green && c.blue > c.green, "\(tone)")
            #expect(abs(c.red - c.blue) < 0.1, "\(tone)")
        }
    }

    /// Read off the drawing, whose sheets were olive throughout.
    @Test("Glass draws its sheets in the cool ink")
    func glassDrawsCool() throws {
        let inks = try Self.inks("Glass")
        let image = try LookRingProbe.bitmap(
            Canvas { context, size in
                LookPattern.glass.draw(
                    with: LookPatternPen(
                        context: context,
                        size: size,
                        inks: inks,
                        stage: .backdrop
                    )
                )
            }
            .frame(width: 320, height: 200),
            scale: 1
        )
        let cool = try (0..<image.pixelsWide).count { x in
            let c = try #require(
                HexColor.parse(LookRingProbe.hex(image, x, 100))
            )
            return c.blue > c.red
        }
        #expect(cool > image.pixelsWide / 2)
    }

    /// The dimmest sheet turned olive at its edge, where the accent
    /// never grows bright enough to read as itself.
    @Test("every Glass sheet has a cool body, a dim one a cool edge")
    func glassIsCool() throws {
        let inks = try Self.inks("Glass")
        let tones = try [0.6, 0.75, 0.85, 0.95, 1].map { gain in
            let ink = LookPatternPen.glassInk(inks, gain)
            return try [0.2, 1].map { t in
                try #require(NSColor(ink(t)).usingColorSpace(.sRGB))
            }
        }
        for sheet in tones {
            let body = sheet[0]
            #expect(body.greenComponent > body.blueComponent)
            #expect(body.blueComponent > body.redComponent)
        }
        for dim in tones.prefix(2).map({ $0[1] }) {
            #expect(dim.blueComponent > dim.redComponent)
        }
        let lit = try #require(tones.last)[1]
        #expect(lit.redComponent > lit.blueComponent)
    }
}

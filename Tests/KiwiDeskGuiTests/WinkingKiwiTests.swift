import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// KiwiOS 09's picture (#3927): no seed cut to a tip or standing on
/// the line, its colours the look's. Every case reads the drawing's
/// own shape, so a round slice is held to the same.
@Suite("Winking kiwi (#3927)")
@MainActor
struct WinkingKiwiTests {
    private static let laptop = CGSize(width: 1440, height: 900)

    private static func inks() throws -> LookGroundInks {
        let look = try #require(
            LookCatalog.bundled(sizes: [laptop])
                .first { $0.name == "KiwiOS 09" }
        )
        return LookGroundInks(look.painted(over: TilingSettings()))
    }

    private static func slice(_ size: CGSize) throws -> WinkingKiwi {
        let inks = try inks()
        var slice: WinkingKiwi?
        let view = Canvas { context, _ in
            slice = WinkingKiwi(
                pen: LookPatternPen(
                    context: context,
                    size: size,
                    inks: inks,
                    stage: .wallpaper
                )
            )
        }
        _ = try LookRingProbe.bitmap(
            view.frame(width: 8, height: 8),
            scale: 1
        )
        return try #require(slice)
    }

    private static let screens = [
        laptop, CGSize(width: 1920, height: 1080),
        CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920),
        CGSize(width: 1024, height: 768), CGSize(width: 208, height: 130),
    ]

    @Test("the bottom edge cuts no seed on a landscape screen")
    func bottomCutsNoSeed() throws {
        for size in Self.screens where size.width >= size.height * 4 / 3 {
            let seeds = try Self.slice(size).seeds
            #expect(seeds.count >= 10, "\(size)")
            for seed in seeds {
                let low = seed.boundingRect.maxY
                #expect(low < size.height, "\(size): \(seed.boundingRect)")
            }
        }
    }

    @Test("no seed stands on the dividing line")
    func lineMeetsNoSeed() throws {
        for size in Self.screens {
            let slice = try Self.slice(size)
            // The line laid upright through the origin.
            let flat = CGAffineTransform(rotationAngle: -WinkingKiwi.slant)
                .translatedBy(x: -slice.centre.x, y: -slice.centre.y)
            for seed in slice.seeds {
                let box = seed.applying(flat).boundingRect
                #expect(
                    box.minX > slice.r * 0.02 || box.maxX < -slice.r * 0.02,
                    "\(size): \(box)"
                )
            }
        }
    }

    @Test("the picture keeps its blue and turns with another accent")
    func turnsWithTheAccent() throws {
        let inks = try Self.inks()
        #expect(
            inks.accent == WinkingKiwi.mixedFor,
            "the picture was mixed for another focus colour"
        )
        #expect(WinkingKiwi.quiet(inks) == "#E0EBFF")
    }
}

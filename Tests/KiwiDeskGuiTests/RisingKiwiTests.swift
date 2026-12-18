import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Kiwi 11's picture (#3927): one fade without rings, the slice
/// whole on a tall screen, no seed cut by the bar, its colours the
/// look's.
@Suite("Rising kiwi (#3927)")
@MainActor
struct RisingKiwiTests {
    private static let laptop = CGSize(width: 1440, height: 900)

    private static func kiwi() throws -> ShelfLook {
        try #require(
            LookCatalog.bundled(sizes: [laptop]).first { $0.name == "Kiwi 11" }
        )
    }

    private static func inks() throws -> LookGroundInks {
        LookGroundInks(try kiwi().painted(over: TilingSettings()))
    }

    private static func slice(_ size: CGSize) throws -> RisingKiwi {
        let inks = try inks()
        var slice: RisingKiwi?
        let view = Canvas { context, _ in
            slice = RisingKiwi(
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

    /// A bump in the fade is a ring round the slice.
    @Test("the light only ever falls with the distance")
    func lightFalls() {
        let steps = stride(from: 0.0, through: 2, by: 0.002)
            .map(RisingKiwi.light)
        for (near, far) in zip(steps, steps.dropFirst()) {
            #expect(near.0 >= far.0 && near.1 >= far.1 && near.2 >= far.2)
        }
        #expect(steps[0].2 > 200 && steps[steps.count - 1].2 < 25)
    }

    @Test("both sides of the slice stay on every screen")
    func sliceFits() throws {
        for size in [
            Self.laptop, CGSize(width: 3440, height: 1440),
            CGSize(width: 1080, height: 1920), CGSize(width: 208, height: 130),
        ] {
            let slice = try Self.slice(size)
            #expect(slice.c.x - slice.r > 0, "\(size)")
            #expect(slice.c.x + slice.r < size.width, "\(size)")
            #expect(slice.c.y - slice.r > size.height * 0.5, "\(size)")
        }
    }

    /// Seeds the bar hides whole are fine; one it cuts leaves a tip.
    /// The bar is as thick on every screen, so a larger one may cut
    /// one (#3927, owner's reference is 1440 by 900).
    @Test(
        "the bar cuts no seed on the smaller laptops",
        arguments: [
            CGSize(width: 1440, height: 900), CGSize(width: 1470, height: 956),
            CGSize(width: 1512, height: 982),
        ]
    )
    func barCutsNoSeed(_ screen: CGSize) throws {
        let slice = try Self.slice(screen)
        let style = try Self.kiwi().painted(over: TilingSettings())
        let top = screen.height - CGFloat(style.kiwishelf.thickness)
        var above = 0
        for seed in slice.seedPlaces {
            let turned = CGAffineTransform(
                translationX: seed.at.x,
                y: seed.at.y
            )
            .rotated(by: seed.angle + seed.lean)
            let box = KiwiSeed.path(seed.length, seed.width)
                .applying(turned).boundingRect
            #expect(box.maxY < top || box.minY > top, "\(box) at \(top)")
            above += box.maxY < top ? 1 : 0
        }
        #expect(above > 10)
    }

    @Test("the picture keeps its blue and turns with another accent")
    func turnsWithTheAccent() throws {
        let inks = try Self.inks()
        #expect(
            inks.accent == RisingKiwi.mixedFor,
            "the picture was mixed for another focus colour"
        )
        let own = LookAccentTurn(from: RisingKiwi.mixedFor, to: inks.accent)
        #expect(own.hex(14, 118, 234) == "#0E76EA")
        let green = LookAccentTurn(from: RisingKiwi.mixedFor, to: "#40D060")
        let c = try #require(HexColor.parse(green.hex(14, 118, 234)))
        #expect(c.green > c.blue && c.green > c.red)
        // A grey has no hue to turn.
        #expect(green.hex(90, 90, 90) == "#5A5A5A")
    }
}

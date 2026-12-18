import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Sakura's picture (#3927): no falling petal lies on a blossom, where
/// it reads as a leaf of it (owner, 2026-12-18). Each case reads the
/// layout the drawing draws from.
@Suite("Sakura branch (#3927)")
@MainActor
struct SakuraBranchTests {
    private static let sizes = [
        CGSize(width: 1280, height: 800), CGSize(width: 1728, height: 1117),
        CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920),
    ]

    private static func layout(_ size: CGSize) throws -> SakuraBranch {
        let look = try #require(
            LookCatalog.bundled(sizes: [size]).first { $0.name == "Sakura" }
        )
        let inks = LookGroundInks(look.painted(over: TilingSettings()))
        var layout: SakuraBranch?
        let view = Canvas { context, _ in
            layout = SakuraBranch(
                pen: LookPatternPen(
                    context: context,
                    size: size,
                    inks: inks,
                    stage: .wallpaper
                )
            )
        }
        _ = try LookRingProbe.bitmap(view.frame(width: 8, height: 8), scale: 1)
        return try #require(layout)
    }

    @Test("no petal lies on a blossom or a side blossom")
    func petalsMissTheBlossoms() throws {
        for size in Self.sizes {
            let branch = try Self.layout(size)
            #expect(!branch.petals.isEmpty, "\(size)")
            for petal in branch.petals {
                let reaches =
                    branch.blossoms.map { ($0.centre, $0.radius) }
                    + branch.sides.map {
                        ($0.centre, $0.radius * SakuraBranch.sideReach)
                    }
                for (flower, reach) in reaches {
                    let gap = hypot(
                        petal.spot.centre.x - flower.x,
                        petal.spot.centre.y - flower.y
                    )
                    #expect(gap >= reach, "\(size) \(petal.spot.centre)")
                }
            }
        }
    }
}

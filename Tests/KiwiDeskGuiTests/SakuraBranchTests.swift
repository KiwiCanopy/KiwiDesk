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

    /// The fall zips the places with the shapes, so a row short in
    /// either list drops a petal without a word.
    @Test("every falling petal has a shape of its own")
    func everyPetalHasAShape() {
        #expect(SakuraPetal.shapes.count == SakuraBranch.falling.count)
        #expect(!SakuraBranch.falling.isEmpty)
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
                    let bound =
                        reach + petal.spot.radius * SakuraBranch.overlap
                    #expect(gap >= bound, "\(size) \(petal.spot.centre)")
                }
            }
        }
    }

    /// No seeded petal falls near a side blossom on these screens, so
    /// the rule is asked there directly: its petals reach past its
    /// radius, and a petal on them lies on it.
    @Test("a petal on a side blossom's reach lies on it")
    func sideBlossomsReach() throws {
        let branch = try Self.layout(Self.sizes[0])
        let side = try #require(branch.sides.first)
        let edge = side.radius * (SakuraBranch.sideReach + 1) / 2
        let petal = CGPoint(x: side.centre.x + edge, y: side.centre.y)
        #expect(branch.lies(petal, 0))
        // A petal's foot just past the reach still lies on it, by its
        // own radius times the overlap.
        let reach = side.radius * SakuraBranch.sideReach
        let size: CGFloat = 40
        let past = reach + size * SakuraBranch.overlap / 2
        let foot = CGPoint(x: side.centre.x - past, y: side.centre.y)
        #expect(branch.lies(foot, size))
        #expect(!branch.lies(foot, 0))
        let far = side.radius * SakuraBranch.sideReach * 2
        #expect(
            !branch.lies(CGPoint(x: side.centre.x - far, y: side.centre.y), 0)
        )
    }
}

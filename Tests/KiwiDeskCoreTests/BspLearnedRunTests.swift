import CoreGraphics
import Testing

@testable import KiwiDeskCore

private let ids = (1...8).map { WindowID(UInt32($0)) }

/// A corroborated learned floor of `span` (two refused asks).
private func floor(_ span: CGFloat) -> [EffectiveSizeBound.Axis] {
    [
        .init(asked: 250, answered: span),
        .init(asked: 200, answered: span),
    ]
}

/// Alternating dwindle at gap 10, min 300, over `width` ×
/// `height`: usable is (10, 10, width − 20, height − 20).
private func context(
    width: CGFloat = 1716,
    height: CGFloat = 1000
) -> LayoutContext {
    var context = LayoutContext(
        bounds: CGRect(x: 0, y: 0, width: width, height: height),
        gaps: .uniform(10)
    )
    context.bsp.strategy = .alternating
    return context
}

/// The device case (#3794): 1696 pt usable, System Settings 845
/// wide, Safari 574 — the row Settings | Ghostty | Safari needs
/// 1739 pt.
private func deviceContext() -> LayoutContext {
    var ctx = context()
    ctx.sizeBounds = [
        ids[0]: EffectiveSizeBound(width: floor(845)),
        ids[3]: EffectiveSizeBound(width: floor(574)),
    ]
    return ctx
}

/// BSP's learned overflow (#3794): at the first window whose
/// following windows cannot fit beside it at their learned floors,
/// those windows scroll as one run along the axis that is short;
/// the count overflow (#2542) is `BspRunTests`'.
@Suite("BSP learned run (#3794)")
@MainActor
struct BspLearnedRunTests {
    private let four = Array(ids.prefix(4))

    @Test("Floors that fit leave the dwindle alone")
    func fittingFloorsKeepTheSplits() throws {
        var ctx = deviceContext()
        ctx.sizeBounds[ids[0]] = EffectiveSizeBound(width: floor(600))
        #expect(BspLayout.zones(for: four, in: ctx)?.isEmpty == true)
        let splits = BspLayout.splits(of: four, in: ctx)
        #expect(splits.count == 3)
        // The rest of the first split folds its row: 300 + 10 + 574.
        let rest = BspLayout.restMinimum(
            of: try #require(splits.first),
            windows: four,
            in: ctx
        ) { Double(ctx.learnedFloor(of: $0, horizontal: true)) }
        #expect(rest.size == 884)
    }

    @Test("Settings stays; the rest scroll sideways as full pages")
    func deviceCaseScrollsTheTail() throws {
        let ctx = deviceContext()
        let zone = try #require(BspLayout.zones(for: four, in: ctx)?.first)
        #expect(zone.members == Array(ids[1..<4]))
        #expect(!zone.vertical)
        // Full height beside Settings; at least Safari's floor wide.
        #expect(zone.region.minY == 10)
        #expect(zone.region.height == 980)
        #expect(zone.region.width >= 574)
        let frames = BspLayout().calculateGeometry(for: four, in: ctx)
        let settings = try #require(frames[ids[0]])
        #expect(settings.minX == 10)
        #expect(settings.height == 980)
        // One window a page, the whole region, though Chrome and
        // Ghostty at 300 pt would fit side by side.
        let run = try #require(zone.run(in: ctx))
        #expect(run.visible.count == 1)
        #expect(frames[ids[1]] == zone.region)
        // Only the split ahead of the run remains for the heal.
        #expect(BspLayout.splits(of: four, in: ctx).count == 1)
    }

    @Test("At the healed ratio Settings draws 845 and the run 841")
    func healedRatioLeavesTheRun841() throws {
        var ctx = deviceContext()
        ctx.bsp.splitRatioH = 845.0 / 1686.0
        let zone = try #require(BspLayout.zones(for: four, in: ctx)?.first)
        #expect(abs(zone.region.width - 841) < 0.01)
        let frames = BspLayout().calculateGeometry(for: four, in: ctx)
        #expect(abs((frames[ids[0]]?.width ?? 0) - 845) < 0.01)
    }

    @Test("A wide owner ratio still leaves the run its floor")
    func runKeepsItsFloorAgainstTheRatio() throws {
        // At 0.61 Settings would take 1028 pt and leave 658: room
        // for the count overflow's 610, below Safari's 700, which
        // the learned run is held to.
        var ctx = deviceContext()
        ctx.sizeBounds[ids[3]] = EffectiveSizeBound(width: floor(700))
        ctx.bsp.splitRatioH = 0.61
        let zone = try #require(BspLayout.zones(for: four, in: ctx)?.first)
        #expect(zone.slots != nil)
        #expect(!zone.vertical)
        #expect(abs(zone.region.width - 700) < 0.01)
    }

    @Test("Longest side cuts the device case the same way")
    func longestSideScrollsTheTail() throws {
        var ctx = deviceContext()
        ctx.bsp.strategy = .longestSide
        let zone = try #require(BspLayout.zones(for: four, in: ctx)?.first)
        #expect(zone.members == Array(ids[1..<4]))
        #expect(!zone.vertical)
    }

    @Test("A forced pass draws the same run")
    func forcedPassKeepsTheRun() throws {
        let normal = deviceContext()
        var forced = normal
        forced.probesBeyondBounds = true
        let zone = try #require(
            BspLayout.zones(for: four, in: normal)?.first
        )
        #expect(BspLayout.zones(for: four, in: forced)?.first == zone)
    }

    @Test("A traveler's big floor reads as the setting")
    func travelerNeverCuts() {
        var ctx = deviceContext()
        ctx.travelers = [ids[0]]
        #expect(BspLayout.zones(for: four, in: ctx)?.isEmpty == true)
    }

    @Test("A floor short across the split scrolls the other way")
    func crossShortfallScrollsAcross() throws {
        // w1 | (w2 over w3): w3's 600 pt height cannot stack under
        // w2 in 700 pt, so w2 and w3 scroll vertically.
        var ctx = context(width: 1000, height: 720)
        ctx.sizeBounds = [ids[2]: EffectiveSizeBound(height: floor(600))]
        let three = Array(ids.prefix(3))
        let zone = try #require(BspLayout.zones(for: three, in: ctx)?.first)
        #expect(zone.members == [ids[1], ids[2]])
        #expect(zone.vertical)
    }

    @Test("A single trailing window is never a run")
    func lastWindowIsNoRun() {
        var ctx = context()
        ctx.sizeBounds = [
            ids[0]: EffectiveSizeBound(width: floor(900)),
            ids[1]: EffectiveSizeBound(width: floor(900)),
        ]
        let two = Array(ids.prefix(2))
        #expect(BspLayout.zones(for: two, in: ctx)?.isEmpty == true)
    }

    @Test("The heal's rest minimum reads the run as its widest page")
    func restMinimumSharesTheFold() throws {
        let ctx = deviceContext()
        let split = try #require(BspLayout.splits(of: four, in: ctx).first)
        let rest = BspLayout.restMinimum(
            of: split,
            windows: four,
            in: ctx
        ) { Double(ctx.learnedFloor(of: $0, horizontal: true)) }
        #expect(rest.size == 574)
        #expect(rest.carrier == ids[3])
    }
}

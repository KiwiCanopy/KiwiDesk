import CoreGraphics
import Testing

@testable import KiwiDeskCore

private let ids = (1...9).map { WindowID(UInt32($0)) }
private let screen = CGRect(x: 0, y: 0, width: 1920, height: 800)

@MainActor
private func isParked(_ frame: CGRect?, in rect: CGRect = screen) -> Bool {
    guard let frame else { return false }
    return TilingEngine.looksStashed(frame, in: rect)
}

/// Usable 1900 × 780: master w1, a stack zone of w2 and w3 that
/// fits both at the configured minimum.
private func context(minimum: CGFloat = 300) -> LayoutContext {
    var context = LayoutContext(
        bounds: screen,
        gaps: .uniform(10),
        focused: ids[1]
    )
    context.minWindowSize = .square(minimum)
    return context
}

/// One refusal: `answered` to an ask of `asked`, never corroborated.
private func refusal(
    _ asked: CGFloat,
    _ answered: CGFloat
) -> EffectiveSizeBound {
    EffectiveSizeBound(height: [.init(asked: asked, answered: answered)])
}

/// A refusal plates a cell, never plans a run (#2774, #3808): a
/// window that answered a span well above its ask — one entry,
/// never corroborated, the way Telegram answered 550, 623 and
/// 584 — shows a plate where its cell is under the least such
/// answer, and the zone keeps its shares.
@Suite("Run floors from a refusal")
@MainActor
struct RunAskedFloorTests {
    private let tiled = Array(ids[0...2])

    /// The span the zone asks w3 with nothing learned, read off the
    /// layout so the entry keys an ask the layout issues.
    private func askedShare() throws -> CGFloat {
        let frames = StackLayout().calculateGeometry(
            for: tiled,
            in: context()
        )
        return try #require(frames[ids[2]]).height
    }

    private func bounded(
        _ bound: EffectiveSizeBound,
        minimum: CGFloat = 300,
        _ edit: (inout LayoutContext) -> Void = { _ in }
    ) -> LayoutContext {
        var ctx = context(minimum: minimum)
        ctx.sizeBounds = [ids[2]: bound]
        edit(&ctx)
        return ctx
    }

    /// Whether w3's cell is plated under `ctx`.
    private func plated(_ ctx: LayoutContext) -> Bool {
        let slots = StackLayout().calculateGeometry(for: tiled, in: ctx)
        return CellPlates.cells(
            slots: slots,
            windows: tiled,
            parked: [],
            context: ctx
        )[ids[2]] != nil
    }

    @Test("A refused share plates its cell; the zone keeps its shares")
    func refusedSharePlates() throws {
        let share = try askedShare()
        #expect(share >= 300)
        let ctx = bounded(refusal(share, 600))
        let frames = StackLayout().calculateGeometry(for: tiled, in: ctx)
        #expect(!isParked(frames[ids[2]]))
        #expect(abs((frames[ids[2]]?.height ?? 0) - share) < 0.5)
        #expect(plated(ctx))
    }

    /// At the margin the answer is a snap's noise; one point past
    /// it, a refusal.
    @Test("A snap's few points plate nothing")
    func snapNoisePlatesNothing() throws {
        let share = try askedShare()
        let margin = EffectiveSizeBound.refusalMargin
        #expect(!plated(bounded(refusal(share, share + margin))))
        #expect(plated(bounded(refusal(share, share + margin + 1))))
    }

    /// Two refusals that disagree, the way Telegram's did: the
    /// plate floor is the smaller, the one the app showed it can
    /// stand at.
    @Test("The least refusal is the plate floor")
    func leastRefusalIsTheFloor() {
        let bound = EffectiveSizeBound(height: [
            .init(asked: 300, answered: 550),
            .init(asked: 400, answered: 700),
        ])
        let ctx = bounded(bound, minimum: 200)
        #expect(ctx.plateFloor(of: ids[2]).height == 550)
    }

    @Test("An answer below its ask plates nothing")
    func ceilingPlatesNothing() throws {
        let share = try askedShare()
        #expect(!plated(bounded(refusal(share + 200, share + 100))))
    }

    @Test("A forced pass asks past the refusal")
    func forcedPassProbes() throws {
        let share = try askedShare()
        let ctx = bounded(refusal(share, 600)) {
            $0.probesBeyondBounds = true
        }
        #expect(!plated(ctx))
    }

    /// The refused floor never reaches what the layout emits: a
    /// fresh ask stays the app's to answer.
    @Test("The refusal never consumes a fresh ask")
    func refusalNeverEmits() {
        let bound = refusal(300, 600)
        #expect(bound.refusedFloor(horizontal: false) == 600)
        #expect(bound.consumedHeight(asking: 450) == nil)
        #expect(bound.minHeight == nil)
    }

    /// A refusal never moves the shape (#3808): an auto-sized
    /// Grid keeps its columns and rows beside one.
    @Test("A refusal leaves an auto Grid's shape alone")
    func refusalKeepsTheGridShape() throws {
        let grid = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        var ctx = LayoutContext(bounds: grid, gaps: .uniform(10))
        ctx.minWindowSize = .square(300)
        ctx.grid.autoSize = true
        let members = Array(ids[0...3])
        let plain = try #require(
            GridLayout.shape(for: members, in: ctx)
        )
        ctx.sizeBounds = [
            ids[0]: EffectiveSizeBound(
                width: [.init(asked: 300, answered: 1200)],
                height: [.init(asked: 300, answered: 900)]
            )
        ]
        let refused = try #require(
            GridLayout.shape(for: members, in: ctx)
        )
        #expect(refused.columns == plain.columns)
        #expect(refused.rows == plain.rows)
    }
}

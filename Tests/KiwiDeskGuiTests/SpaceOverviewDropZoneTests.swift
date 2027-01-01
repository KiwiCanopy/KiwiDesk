import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// What a drop on each part of a drawn window does (#4528).
@Suite("Space overview drop zones (#4528)")
struct SpaceOverviewDropZoneTests {
    private func drop(
        _ along: CGFloat,
        of length: CGFloat,
        reversed: Bool = false,
        swaps: Bool = true,
        holding held: DropFlow.Drop? = nil
    ) -> DropFlow.Drop {
        DropFlow(horizontal: false, reversed: reversed).drop(
            at: CGPoint(x: 0, y: along),
            in: CGSize(width: 10, height: length),
            swaps: swaps,
            holding: held
        )
    }

    @Test("a quarter is the edge, at least 16 points and at most 48")
    func zones() {
        #expect(drop(24, of: 100) == .beside(.before))
        #expect(drop(26, of: 100) == .swap)
        #expect(drop(76, of: 100) == .beside(.after))
        #expect(drop(47, of: 400) == .beside(.before))
        #expect(drop(49, of: 400) == .swap)
        #expect(drop(15, of: 40) == .swap)
        #expect(drop(13, of: 40) == .beside(.before))
        #expect(drop(16, of: 34) == .beside(.before))
        #expect(drop(18, of: 34) == .beside(.after))
        #expect(drop(10, of: 100, reversed: true) == .beside(.after))
    }

    @Test("several windows never swap: each half is an edge")
    func several() {
        #expect(drop(49, of: 100, swaps: false) == .beside(.before))
        #expect(drop(51, of: 100, swaps: false) == .beside(.after))
    }

    @Test("a swap shown before opens no swap where there is none")
    func holdsNoSwap() {
        #expect(
            drop(49, of: 100, swaps: false, holding: .swap)
                == .beside(.before)
        )
        #expect(drop(18, of: 34, holding: .swap) == .beside(.after))
    }

    @Test("the drop shown now keeps its part four points longer")
    func holds() {
        #expect(drop(28, of: 100, holding: .beside(.before)) != .swap)
        #expect(drop(30, of: 100, holding: .beside(.before)) == .swap)
        #expect(drop(22, of: 100, holding: .swap) == .swap)
        #expect(drop(77, of: 100, holding: .swap) == .swap)
        #expect(drop(72, of: 100, holding: .beside(.after)) != .swap)
        #expect(
            drop(47, of: 100, swaps: false, holding: .beside(.after))
                == .beside(.after)
        )
    }
}

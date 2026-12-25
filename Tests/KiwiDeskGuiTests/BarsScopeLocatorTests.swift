import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The picture over the Screen or area picker (#4152 ▸ lane 6): each
/// connected screen in place, cut into its stored areas, the picked
/// ones marked.
@Suite("Bars scope locator (#4152)")
struct BarsScopeLocatorTests {
    private static let canvas = CGSize(width: 280, height: 72)

    private static func display(
        _ id: UInt32,
        _ name: String,
        x: CGFloat,
        width: CGFloat = 1920
    ) -> Display {
        Display(
            id: DisplayID(id),
            name: name,
            frame: CGRect(x: x, y: 0, width: width, height: 1080)
        )
    }

    /// A screen cut side by side at `cut` thousandths.
    private static func halves(_ cut: Int = 500) -> ScreenShares {
        ScreenShares(areas: [
            ScreenArea(id: 0, x: 0, y: 0, w: cut, h: 1000, name: nil),
            ScreenArea(
                id: 1,
                x: cut,
                y: 0,
                w: 1000 - cut,
                h: 1000,
                name: nil
            ),
        ])
    }

    private func layout(
        _ displays: [Display],
        shares: [String: ScreenShares] = [:],
        scopes: [String],
        picked: String?
    ) -> BarsScopeLocator.Layout {
        BarsScopeLocator.layout(
            displays: displays,
            mainID: displays.first?.id,
            order: .leftToRight(displays),
            shares: shares,
            scopes: scopes,
            picked: picked,
            canvas: Self.canvas
        )
    }

    @Test("one unsplit screen draws nothing")
    func oneScreen() {
        let one = [Self.display(900_721, "A", x: 0)]
        #expect(layout(one, scopes: ["1/1"], picked: nil).panes.isEmpty)
    }

    @Test("All screens marks every pane; a pick marks its own")
    func picks() {
        let two = [
            Self.display(900_721, "A", x: 0),
            Self.display(900_722, "B", x: 1920),
        ]
        let scopes = ["2/1", "2/2"]
        let all = layout(two, scopes: scopes, picked: nil)
        #expect(all.panes.map(\.picked) == [true, true])
        #expect(all.size.height <= Self.canvas.height)
        #expect(all.size.width <= Self.canvas.width)
        let second = layout(two, scopes: scopes, picked: "2/2")
        let sorted = second.panes.sorted { $0.rect.minX < $1.rect.minX }
        #expect(sorted.map(\.picked) == [false, true])
        #expect(second.outlined.isEmpty)
        // Another count's number is no screen here.
        let other = layout(two, scopes: scopes, picked: "3/2")
        #expect(other.panes.allSatisfy { !$0.picked })
        #expect(other.outlined.isEmpty)
    }

    @Test("a split screen draws its areas a gap apart")
    func split() throws {
        let one = [Self.display(900_721, "A", x: 0)]
        let result = layout(
            one,
            shares: ["1/1": Self.halves()],
            scopes: ["1/1", "1/1#1"],
            picked: "1/1#1"
        )
        let panes = result.panes.sorted { $0.rect.minX < $1.rect.minX }
        #expect(panes.map(\.picked) == [false, true])
        let left = try #require(panes.first).rect
        let right = try #require(panes.last).rect
        #expect(right.minX - left.maxX == BarsScopeLocator.gap)
        #expect(left.minX == BarsScopeLocator.gap)
        #expect(right.maxX == result.size.width - BarsScopeLocator.gap)
        #expect(result.outlined.isEmpty)
    }

    /// A cut through one screen and two screens side by side must not
    /// look alike.
    @Test("two screens stand farther apart than two areas")
    func screensStandApart() throws {
        let two = [
            Self.display(900_721, "A", x: 0),
            Self.display(900_722, "B", x: 1920),
        ]
        let rects = layout(
            two,
            shares: ["2/1": Self.halves()],
            scopes: ["2/1", "2/1#1", "2/2"],
            picked: nil
        ).panes.map(\.rect).sorted { $0.minX < $1.minX }
        try #require(rects.count == 3)
        #expect(rects[2].minX - rects[1].maxX > rects[1].minX - rects[0].maxX)
    }

    /// The page edits an area too small to draw, so it shows it.
    @Test("a split below the floor still draws its areas")
    func belowTheFloor() {
        let one = [Self.display(900_721, "A", x: 0, width: 1000)]
        let result = layout(
            one,
            shares: ["1/1": Self.halves(100)],
            scopes: ["1/1", "1/1#1"],
            picked: "1/1"
        )
        #expect(result.panes.count == 2)
        #expect(result.panes.filter(\.picked).count == 1)
    }

    @Test("a value left by an old split outlines its screen")
    func leftoverArea() {
        let two = [
            Self.display(900_721, "A", x: 0),
            Self.display(900_722, "B", x: 1920),
        ]
        let result = layout(
            two,
            scopes: ["2/1", "2/2", "2/2#3"],
            picked: "2/2#3"
        )
        #expect(result.panes.allSatisfy { !$0.picked })
        let second = result.panes.max { $0.rect.minX < $1.rect.minX }
        #expect(result.outlined == [second?.rect].compactMap { $0 })
    }

    /// Two screens of one model answer to one fingerprint.
    @Test("twins share a pick")
    func twins() {
        let two = [
            Self.display(900_721, "A", x: 0),
            Self.display(900_722, "A", x: 1920),
        ]
        let result = layout(two, scopes: ["2/1", "2/2"], picked: "2/2")
        #expect(result.panes.map(\.picked) == [true, true])
    }
}

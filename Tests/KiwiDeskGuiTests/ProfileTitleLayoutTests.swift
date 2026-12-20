import CoreGraphics
import Testing

@testable import KiwiDesk

/// How a profile row's title breaks (#4088): the badges drop before
/// the name shortens, and no child is lost, whatever the width.
@Suite("A profile title drops its badges before its name (#4088)")
struct ProfileTitleLayoutTests {
    private typealias Title = ProfileTitleLayout

    /// Name 100, rename button 22, then badges of 40, 130 and 60:
    /// 376 on one line with its gaps.
    private static let sizes = [100, 22, 40, 130, 60].map {
        CGSize(width: $0, height: $0 == 22 ? 22 : 15)
    }

    private func counts(_ available: CGFloat) -> [Int] {
        Title.lines(Self.sizes, in: available).map(\.sizes.count)
    }

    @Test("one line where it fits, the badges below where it does not")
    func breaks() {
        #expect(Title.spacing == 6)
        #expect(counts(.infinity) == [5])
        #expect(counts(376) == [5])
        #expect(counts(375) == [2, 3])
        #expect(counts(242) == [2, 3])
        #expect(counts(241) == [2, 2, 1])
        #expect(counts(0) == [2, 1, 1, 1])
    }

    @Test("the name alone shortens, and only under its own line")
    func nameShortens() {
        let kept = Title.lines(Self.sizes, in: 128)[0]
        #expect(kept.sizes == Array(Self.sizes.prefix(2)))
        let rounded = Title.lines(Self.sizes, in: 127.6)[0]
        #expect(rounded == kept)
        let cut = Title.lines(Self.sizes, in: 90)[0]
        #expect(cut.width == 90)
        #expect(cut.sizes[1] == Self.sizes[1])
        #expect(Title.lines(Self.sizes, in: 0)[0].sizes[0].width == 0)
    }

    @Test("placing at the measured width breaks the same lines")
    func placesWhatItMeasured() {
        for available in stride(from: CGFloat(130), through: 400, by: 1) {
            let measured = Title.lines(Self.sizes, in: available)
            let width = measured.map(\.width).max() ?? 0
            #expect(Title.lines(Self.sizes, in: width) == measured)
            #expect(Title.lines(Self.sizes, in: width - 0.4) == measured)
            #expect(measured.flatMap(\.sizes) == Self.sizes)
        }
    }

    @Test("children stand side by side, centred, lines below each other")
    func origins() {
        #expect(Title.lineSpacing == 3)
        let lines = Title.lines(Self.sizes, in: 241)
        #expect(
            Title.origins(lines) == [
                CGPoint(x: 0, y: 3.5), CGPoint(x: 106, y: 0),
                CGPoint(x: 0, y: 25), CGPoint(x: 46, y: 25),
                CGPoint(x: 0, y: 43),
            ]
        )
    }

    @Test("a row with no badges, one child or none holds one line")
    func fewChildren() {
        for count in 0...2 {
            let sizes = Array(Self.sizes.prefix(count))
            #expect(Title.lines(sizes, in: 10).count == 1)
            #expect(Title.lines(sizes, in: .infinity)[0].sizes == sizes)
        }
    }
}

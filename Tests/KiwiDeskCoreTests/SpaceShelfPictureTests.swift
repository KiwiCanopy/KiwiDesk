import AppKit
import Testing

@testable import KiwiDeskCore

/// A Space's bars as still pictures (#4528).
@Suite(
    "The pictures of a Space's bars (#4528)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct SpaceShelfPictureTests {
    private func makeCore(
        _ change: (inout KiwiShelf) -> Void = { _ in }
    ) -> KiwiCore {
        let core = SpaceShelfTests().makeCore()
        change(&core.tiler.settings.kiwishelf)
        return core
    }

    private func pictures(
        _ shelf: SpaceShelf,
        scale: CGFloat = 1,
        appearance: NSAppearance.Name = .aqua,
        among old: [SpaceShelfPicture] = []
    ) throws -> [SpaceShelfPicture] {
        let look = try #require(NSAppearance(named: appearance))
        return (0..<shelf.count).compactMap {
            shelf.picture($0, scale: scale, appearance: look, among: old)
        }
    }

    /// Every copy of the shelf's settings a draw reads.
    private func worn(_ shelf: SpaceShelf) -> [KiwiShelf] {
        shelf.shelves.flatMap {
            [$0.shelf, $0.space?.style.shelf, $0.app?.style.shelf]
                .compactMap { $0 }
        }
    }

    /// The Fill ends where `plate` says; clear beside it.
    private func standsInPlace(
        _ picture: SpaceShelfPicture,
        _ scale: CGFloat
    ) throws {
        let map = NSBitmapImageRep(cgImage: picture.image)
        let plate = picture.plate.offsetBy(
            dx: -picture.frame.minX,
            dy: -picture.frame.minY
        )
        func alpha(_ x: CGFloat, _ y: CGFloat) throws -> CGFloat {
            try #require(
                map.colorAt(x: Int(x * scale), y: Int(y * scale))
            ).alphaComponent
        }
        for (inside, outside) in [
            (plate.minY + 2, plate.minY - 2),
            (plate.maxY - 2, plate.maxY + 1.5),
        ] {
            #expect(try alpha(plate.midX, inside) > 0.9)
            #expect(try alpha(plate.midX, outside) < 0.1)
        }
        for (inside, outside) in [
            (plate.minX + 2, plate.minX - 2),
            (plate.maxX - 2, plate.maxX + 1.5),
        ] {
            #expect(try alpha(inside, plate.midY) > 0.9)
            #expect(try alpha(outside, plate.midY) < 0.1)
        }
    }

    /// How much of `picture` is inked at all.
    private func inked(_ picture: SpaceShelfPicture) -> Double {
        let map = NSBitmapImageRep(cgImage: picture.image)
        var (on, all) = (0, 0)
        for x in stride(from: 0, to: map.pixelsWide, by: 5) {
            for y in stride(from: 0, to: map.pixelsHigh, by: 3) {
                all += 1
                let alpha = map.colorAt(x: x, y: y)?.alphaComponent ?? 0
                if alpha > 0.5 { on += 1 }
            }
        }
        return Double(on) / Double(max(all, 1))
    }

    @Test(
        "each bar is inked, in its place, with no panel made",
        arguments: [1, 2] as [CGFloat]
    )
    func drawn(scale: CGFloat) throws {
        let core = makeCore { $0.fillColor = "#336699FF" }
        let shelf = try #require(core.spaceShelf(of: "2"))
        let made = ShelfOverlay.panelsMade
        let pictures = try pictures(shelf, scale: scale)
        #expect(ShelfOverlay.panelsMade == made)
        #expect(pictures.count == 2)
        let whole = CGRect(origin: .zero, size: shelf.bounds.size)
        for picture in pictures {
            #expect(!picture.plate.isEmpty)
            #expect(whole.contains(picture.plate))
            #expect(picture.frame.contains(picture.plate))
            #expect(picture.radius != nil)
            #expect(
                CGFloat(picture.image.width) == picture.frame.width * scale
            )
            #expect(
                CGFloat(picture.image.height)
                    == picture.frame.height * scale
            )
            #expect(inked(picture) > 0.6)
            try standsInPlace(picture, scale)
        }
        // Top first, as the strips stand.
        #expect(pictures[0].plate.midY != pictures[1].plate.midY)
    }

    /// Glass has nothing behind it to blur in a picture.
    @Test("glass becomes the solid Fill in every copy, not on the desk")
    func standsDown() throws {
        try LiquidGlassGate.pinning(reduce: false) {
            let core = makeCore {
                $0.liquidGlass = true
                $0.fillColor = "#33669940"
            }
            let worn = worn(try #require(core.spaceShelf(of: "2")))
            #expect(worn.count == 4)
            let isGlass = LiquidGlassGate.drawsGlass
            for shelf in worn {
                #expect(shelf.liquidGlass == false || !isGlass)
                #expect(
                    HexColor.parse(shelf.fillColor)?.alpha
                        == (isGlass ? 1 : 0x40 / 255.0)
                )
            }
            let live = core.tiler.settings.kiwishelf
            #expect(live.liquidGlass)
            #expect(live.fillColor == "#33669940")
        }
    }

    @Test("glass without a colour takes one its items stand out from")
    func noColour() throws {
        try LiquidGlassGate.pinning(reduce: false) {
            guard LiquidGlassGate.drawsGlass else { return }
            for (ink, plain) in [("#FFFFFF", 0.0), ("#000000", 1.0)] {
                let core = makeCore {
                    $0.liquidGlass = true
                    $0.fillColor = "#00000000"
                    $0.itemColor = ink
                }
                let worn = worn(try #require(core.spaceShelf(of: "2")))
                for shelf in worn {
                    let fill = try #require(
                        HexColor.parse(shelf.fillColor)
                    )
                    #expect(fill.red == plain)
                    #expect(
                        abs(fill.alpha - ShelfChipView.leastFill) < 0.01
                    )
                }
            }
        }
    }

    @Test("a shelf without glass is pictured as it is")
    func noGlass() throws {
        try LiquidGlassGate.pinning(reduce: false) {
            for hex in ["#33669940", "#00000000"] {
                let core = makeCore {
                    $0.liquidGlass = false
                    $0.fillColor = hex
                }
                for shelf in worn(try #require(core.spaceShelf(of: "2"))) {
                    #expect(shelf == core.tiler.settings.kiwishelf)
                }
            }
        }
    }

    @Test("one the same is taken, another draws again")
    func redraws() throws {
        let core = makeCore()
        let shelf = try #require(core.spaceShelf(of: "2"))
        let first = try pictures(shelf)
        func taken(_ next: [SpaceShelfPicture]) -> [Bool] {
            zip(next, first).map { $0.image === $1.image }
        }
        let again = try #require(core.spaceShelf(of: "2"))
        #expect(taken(try pictures(again, among: first)) == [true, true])
        #expect(
            taken(try pictures(again, scale: 2, among: first))
                == [false, false]
        )
        #expect(
            taken(
                try pictures(again, appearance: .darkAqua, among: first)
            ) == [false, false]
        )
        core.state.apply(.windowTitleChanged(WindowID(4), "Other"))
        let other = try #require(core.spaceShelf(of: "2"))
        #expect(other != shelf)
        // Each bar for itself: the App Bar alone writes titles.
        #expect(
            Set(taken(try pictures(other, among: first))) == [true, false]
        )
        BarFont.invalidate()
        #expect(taken(try pictures(again, among: first)) == [false, false])
    }

    /// The same Space's bars, so only what a draw reads beside them moves.
    @Test("Reduce transparency draws again, on and off")
    func redrawsReduced() throws {
        let shelf = try #require(makeCore().spaceShelf(of: "2"))
        func drawn(
            _ reduces: Bool,
            among old: [SpaceShelfPicture] = []
        ) throws -> [SpaceShelfPicture] {
            try LiquidGlassGate.pinning(reduce: reduces) {
                try pictures(shelf, among: old)
            }
        }
        for reduces in [false, true] {
            let first = try drawn(reduces)
            #expect(first.count == 2)
            let same = try drawn(reduces, among: first)
            #expect(zip(same, first).allSatisfy { $0.image === $1.image })
            let other = try drawn(!reduces, among: first)
            #expect(zip(other, first).allSatisfy { $0.image !== $1.image })
        }
    }
}

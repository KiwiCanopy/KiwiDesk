import AppKit
import Testing

@testable import KiwiDeskCore

/// The Fill under a name on a picture of a Space (#4528).
@Suite("A shelf chip's Fill (#4528)")
@MainActor
struct ShelfChipFillTests {
    private func fill(
        _ color: String,
        ink: String,
        isCurrent: Bool = false
    ) -> String {
        var look = SpaceBarLook()
        look.shelf.fillColor = color
        look.shelf.fillFade = 0.4
        look.itemColor = isCurrent ? color : ink
        look.activeItemColor = isCurrent ? ink : color
        let made = ShelfChipView.readable(
            look,
            for: ShelfChipView.Face([], isCurrent: isCurrent)
        )
        #expect(made.shelf.fillFade == 0)
        return made.fillColor
    }

    @Test("a Fill strong enough stays the user's own")
    func strong() {
        #expect(fill("#2C2C2EB3", ink: "#FFFFFF") == "#2C2C2EB3")
        #expect(fill("#F2F2F7B3", ink: "#FFFFFF") == "#F2F2F7B3")
    }

    @Test("a faint Fill keeps its hue at half strength")
    func faint() {
        #expect(fill("#1A1B2620", ink: "#FFFFFF") == "#1A1B2680")
        #expect(fill("#F2F2F720", ink: "#000000") == "#F2F2F780")
    }

    @Test("a faint Fill on its ink's own side turns to the other")
    func sameSide() {
        #expect(fill("#FFFFFF20", ink: "#FFFFFF") == "#00000080")
        #expect(fill("#00000020", ink: "#000000") == "#FFFFFF80")
    }

    @Test("the current Space's name is judged by its own ink")
    func current() {
        #expect(
            fill("#FFFFFF20", ink: "#FFFFFF", isCurrent: true) == "#00000080"
        )
        #expect(
            fill("#1A1B2620", ink: "#FFFFFF", isCurrent: true) == "#1A1B2680"
        )
    }

    @Test("a Fill stored without its \"#\" keeps its hue")
    func bare() {
        #expect(fill("1A1B2620", ink: "#FFFFFF") == "#1A1B2680")
    }

    @Test("the chip hands the gate a Fill already readable")
    func aheadOfTheGate() {
        var look = SpaceBarLook()
        look.shelf.fillColor = "#FFFFFF20"
        look.itemColor = "#FFFFFF"
        let chip = ShelfChipView()
        chip.show(ShelfChipView.Face([.text("1")]), look: look)
        #expect(chip.stored.fillColor == "#00000080")
        // Reduce transparency makes this Fill opaque, hue kept.
        #expect(LiquidGlassGate.opaque(chip.stored.fillColor) == "#000000")
    }

    @Test("a width is measured again only for another face, look or font set")
    func widthKept() {
        let chip = ShelfChipView()
        let real = chip.measure
        var measured = 0
        chip.measure = {
            measured += 1
            return real($0, $1)
        }
        var look = SpaceBarLook()
        var face = ShelfChipView.Face([.text("1")])
        let first = chip.width(face, in: look)
        #expect(chip.width(face, in: look) == first)
        #expect(measured == 1)
        face.parts = [.text("A longer name")]
        let longer = chip.width(face, in: look)
        #expect(longer > first)
        #expect(measured == 2)
        face.height = 40
        #expect(chip.width(face, in: look) > longer)
        #expect(measured == 3)
        face.textSize = 20
        _ = chip.width(face, in: look)
        #expect(measured == 4)
        face.isBold = false
        _ = chip.width(face, in: look)
        #expect(measured == 5)
        look.shelf.fontFamily = KiwiShelf.systemMonospacedFontFamily
        _ = chip.width(face, in: look)
        #expect(measured == 6)
        BarFont.invalidate()
        _ = chip.width(face, in: look)
        #expect(measured == 7)
        _ = chip.width(face, in: look)
        #expect(measured == 7)
    }

    @Test("no Fill at all stands out from the ink")
    func none() {
        #expect(fill("#00000000", ink: "#FFFFFF") == "#00000080")
        #expect(fill("#FFFFFF00", ink: "#000000") == "#FFFFFF80")
    }
}

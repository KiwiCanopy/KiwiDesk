import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The look picker's order and a saved look's wallpaper line (#3966):
/// the user's own looks lead, nothing is hidden, and only a look whose
/// pictures are in the library says that it sets its wallpaper.
@Suite("Look picker order (#3966)")
@MainActor
struct LookPickerOrderTests {
    static let a = String(repeating: "a", count: 64) + ".png"
    static let b = String(repeating: "b", count: 64) + ".png"

    /// A core whose library holds Glass 2, a copy that only adds
    /// `wallpaper`, then Mine; it wears the shipped Glass.
    private func core(_ wallpaper: LookWallpaper) throws -> KiwiCore {
        let core = makeTestCore()
        let glass = try #require(core.bundledLooks.first)
        var copy = glass
        copy.name = "Glass 2"
        copy.wallpaper = wallpaper
        try core.lookLibrary.save(copy)
        var mine = glass
        mine.name = "Mine"
        mine.colors["border.focused_color"] = "#123456"
        try core.lookLibrary.save(mine)
        glass.apply(to: &core.tiler.settings)
        return core
    }

    /// A 1 x 1 picture, its bytes told apart by `tail`.
    private func picture(_ core: KiwiCore, _ tail: UInt8) throws -> String {
        let pixel = try #require(
            Data(
                base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAAB"
                    + "CAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9"
                    + "awAAAABJRU5ErkJggg=="
            )
        )
        return try core.wallpaperLibrary.add(pixel + Data([tail]))
    }

    @Test("own looks come newest first, the shipped ones after, all shown")
    func ownLooksLead() throws {
        let core = try core(.all(Self.a))
        let (cards, worn) = LookPickerController(core: core).cards()
        let shipped = core.bundledLooks.map(\.name)
        #expect(cards.map(\.look.name) == ["Mine", "Glass 2"] + shipped)
        #expect(
            cards.map(\.kind)
                == [.saved, .saved] + shipped.map { _ in .bundled }
        )
        // It opens on the worn look, not on the first card.
        #expect(worn == 2)
        core.tiler.settings.borderStyle.focusedColor = "#654321"
        let unsaved = LookPickerController(core: core).cards()
        #expect(unsaved.entries.first?.kind == .current)
        #expect(unsaved.entries[1].look.name == "Mine")
        #expect(unsaved.worn == 0)
    }

    @Test("a saved look of a shipped one's name is not taken for it")
    func wornIsTheLookNotTheName() throws {
        let core = makeTestCore()
        let glass = try #require(core.bundledLooks.first)
        var other = glass
        other.colors["border.focused_color"] = "#123456"
        let cards = LookPickerEntry.cards(
            current: nil,
            bundled: [glass],
            saved: [other],
            copies: OwnWallpaperCopies(),
            awaitsSync: { _ in false }
        )
        #expect(LookPickerController.wornIndex(of: glass, in: cards) == 1)
        #expect(LookPickerController.wornIndex(of: other, in: cards) == 0)
    }

    @Test("a look says it sets its wallpaper while its files are there")
    func saysItsWallpaper() throws {
        LocalizationManager.shared.select("en")
        let plain = makeTestCore()
        let first = try picture(plain, 1)
        // `b` is a name with no file behind it.
        for (wallpaper, sets) in [
            (LookWallpaper.all(first), true),
            (.all(Self.b), false),
            (.perScreen([1: first, 2: Self.b]), false),
        ] {
            let core = try core(wallpaper)
            #expect(try picture(core, 1) == first)
            let cards = LookPickerController(core: core).cards().entries
            let copy = try #require(
                cards.first { $0.look.name == "Glass 2" }
            )
            let mine = try #require(cards.first { $0.look.name == "Mine" })
            let line = sets ? "Sets its wallpaper" : ""
            #expect(LookPickerText.subtitle(copy, worn: false) == line)
            #expect(LookPickerText.subtitle(mine, worn: false).isEmpty)
            #expect(
                Self.spoken(copy)
                    == (sets
                        ? "Glass 2, Sets its wallpaper, 2 of 8"
                        : "Glass 2, 2 of 8")
            )
            #expect(Self.spoken(mine) == "Mine, 2 of 8")
            for own in [copy, mine] {
                #expect(LookPickerText.subtitle(own, worn: true) == "Worn now")
                #expect(
                    Self.spoken(own, worn: true)
                        == "\(own.look.name), Worn now, 2 of 8"
                )
            }
        }
    }

    private static func spoken(
        _ entry: LookPickerEntry,
        worn: Bool = false
    ) -> String {
        LookPickerText.spoken(entry, worn: worn, position: 2, count: 8)
    }

    /// Else the key hint jumps as the selection passes an own look.
    @Test("a card with no line keeps the caption's height")
    func blankLineKeepsItsHeight() throws {
        LocalizationManager.shared.select("en")
        let glass = try #require(makeTestCore().bundledLooks.first)
        let heights = [false, true].map { sets in
            let model = LookPickerModel(
                cards: [
                    LookPickerEntry(
                        look: glass,
                        kind: .saved,
                        setsWallpaper: sets
                    )
                ],
                worn: nil,
                settings: TilingSettings(),
                spaceLabels: []
            )
            return NSHostingView(
                rootView: LookPickerCaption(
                    model: model,
                    pictures: model.pictures,
                    grounds: model.grounds,
                    geometry: LookPickerGeometry(
                        screen: CGSize(width: 1512, height: 982),
                        menuBar: 30
                    )
                )
            ).fittingSize.height
        }
        #expect(heights[0] == heights[1])
        #expect(heights[0] > 0)
    }

    @Test("a fresh step wraps from the last shipped look to the newest own")
    func wraps() throws {
        let core = try core(.all(Self.a))
        let cards = LookPickerController(core: core).cards()
        let model = LookPickerModel(
            cards: cards.entries,
            worn: cards.entries.count - 1,
            settings: core.tiler.settings,
            spaceLabels: []
        )
        model.handle(.step(1), repeated: false)
        #expect(model.selected?.look.name == "Mine")
        #expect(model.wrapped)
    }
}

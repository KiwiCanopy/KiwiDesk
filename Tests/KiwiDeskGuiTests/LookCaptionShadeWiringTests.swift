import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The look picker takes its text's shade from the one rule (#3976),
/// for every kind of card, once and ahead of the steps.
@Suite("Look caption shade wiring (#3976)")
@MainActor
struct LookCaptionShadeWiringTests {
    /// A step must find the shade there: measuring draws a backdrop.
    @Test("each card is measured once, as the picker opens")
    func measuredOnceAtOpening() async throws {
        var measured: [String] = []
        let shade = LookCaptionShade(
            onLight: true,
            tone: SIMD3(repeating: 1),
            strength: 0.5
        )
        let looks = LookPickerGroundTests.shipped
        let model = LookPickerModel(
            cards: looks.map { LookPickerEntry(look: $0, kind: .bundled) },
            worn: 1,
            settings: TilingSettings(),
            spaceLabels: [],
            grounds: LookPickerGrounds(
                pause: {},
                measure: { entry, _ in
                    measured.append(entry.look.name)
                    return { shade }
                },
                draw: nil
            )
        )
        #expect(measured == [looks[1].name])
        await model.grounds.measuring?.value
        #expect(Set(measured) == Set(looks.map(\.name)))
        #expect(measured.count == looks.count)
        for _ in looks { model.handle(.step(1), repeated: false) }
        await model.grounds.measuring?.value
        #expect(measured.count == looks.count)
        let drawn = model.grounds.shade(
            of: model.selected,
            over: model.settings
        )
        #expect(drawn == shade)
    }

    nonisolated private static let shade = LookCaptionShade(
        onLight: false,
        tone: SIMD3(repeating: 0.2),
        strength: 0.4
    )

    /// The smooth picture carries the shade in its pixels, so the
    /// drawing is handed it, and a wear under way draws none.
    @Test("each smooth backdrop is drawn with its shade, none after a stop")
    func drawnWithItsShade() async {
        var drawn: [LookCaptionShade?] = []
        var measured = 0
        let looks = LookPickerGroundTests.shipped
        let entries = looks.prefix(2).map {
            LookPickerEntry(look: $0, kind: .bundled)
        }
        func grounds() -> LookPickerGrounds {
            LookPickerGrounds(
                pause: {},
                measure: { _, _ in
                    measured += 1
                    return { Self.shade }
                },
                draw: { _, _, shade in
                    drawn.append(shade)
                    return nil
                }
            )
        }
        let running = grounds()
        running.measure(entries, over: TilingSettings())
        await running.measuring?.value
        running.prepare(entries, over: TilingSettings())
        await running.work?.value
        #expect(drawn == [Self.shade, Self.shade])
        #expect(measured == 2, "a drawing takes the shade that is there")
        drawn = []
        let stopped = grounds()
        stopped.measure(entries, over: TilingSettings())
        let rest = stopped.measuring
        stopped.stop()
        await rest?.value
        #expect(stopped.shade(of: entries[0], over: TilingSettings()) != nil)
        #expect(stopped.shade(of: entries[1], over: TilingSettings()) == nil)
    }

    /// ⌘S swaps the card for one without the wallpaper, whose ground has
    /// a key of its own.
    @Test("a quick-saved card has its shade at once")
    func quickSaveIsMeasured() {
        let looks = LookPickerGroundTests.shipped
        let model = LookPickerModel(
            cards: [LookPickerEntry(look: looks[0], kind: .current)],
            worn: 0,
            settings: TilingSettings(),
            spaceLabels: [],
            grounds: LookPickerGrounds(
                measure: { _, _ in { Self.shade } },
                draw: nil
            )
        )
        model.onQuickSave = { looks[1] }
        model.handle(.save, repeated: false)
        #expect(model.selected?.look == looks[1])
        let shade = model.grounds.shade(
            of: model.selected,
            over: model.settings
        )
        #expect(shade == Self.shade)
    }

    /// A wear that begins while the loop measures draws nothing more.
    @Test("a stop while a card is measured draws nothing")
    func stopWhileMeasuring() async {
        var draws = 0
        var queue: LookPickerGrounds?
        let grounds = LookPickerGrounds(
            pause: {},
            measure: { _, _ in
                queue?.stop()
                return { Self.shade }
            },
            draw: { _, _, _ in
                draws += 1
                return nil
            }
        )
        queue = grounds
        let glass = LookPickerEntry(
            look: LookPickerGroundTests.shipped[0],
            kind: .bundled
        )
        grounds.prepare([glass], over: TilingSettings())
        await grounds.work?.value
        #expect(draws == 0)
        #expect(grounds.shade(of: glass, over: TilingSettings()) == nil)
        queue = nil
    }

    /// The backdrop and the caption read one selection and one shade, so
    /// no step, however quick, waits for a colour of its own.
    @Test("a quick step takes picture, shade and ink at once")
    func quickStepsKeepTogether() async throws {
        let geometry = LookCaptionShadeTests.geometry
        let shipped = LookPickerGroundTests.shipped
        let names = ["KiwiOS 09", "Kiwi 11", "Sakura"]
        let cards = try names.map { name in
            LookPickerEntry(
                look: try #require(shipped.first { $0.name == name }),
                kind: .bundled
            )
        }
        let model = LookPickerModel(
            cards: cards,
            worn: 0,
            settings: TilingSettings(),
            spaceLabels: [],
            grounds: LookPickerGrounds(
                measure: {
                    LookPickerGroundDrawing.shade($0, over: $1, in: geometry)
                },
                draw: nil
            )
        )
        await model.grounds.measuring?.value
        var light: [Bool] = []
        for step in 0..<6 {
            let entry = try #require(model.selected)
            let own = LookPickerGroundDrawing.shade(
                entry,
                over: model.settings,
                in: geometry
            )()
            let shown = model.grounds.shade(of: entry, over: model.settings)
            // Two drawings of one look may differ in a pixel's last bit.
            #expect(shown != nil && shown?.onLight == own?.onLight)
            let apart = (shown?.strength ?? 9) - (own?.strength ?? 0)
            #expect(abs(apart) < 0.05, "\(entry.id): \(apart)")
            if step < 3 { light.append(shown?.onLight == true) }
            // No wait between the steps: what they need is there.
            model.handle(.step(1), repeated: false)
        }
        #expect(light == [true, false, false])
    }

    /// ProPhoto's own curve would thin the shade by a quarter.
    @Test("a photo in another colour space reads alike")
    func otherSpacesRead() throws {
        let image = try LookCaptionShadeTests.picture(
            CGColor(srgbRed: 0.05, green: 0.15, blue: 0.4, alpha: 1),
            [(LookCaptionShadeTests.spot(0.3), LookCaptionShadeTests.grey(1))]
        )
        for name in [CGColorSpace.rommrgb, CGColorSpace.displayP3] {
            let space = try #require(CGColorSpace(name: name))
            let context = try #require(
                CGContext(
                    data: nil,
                    width: image.width,
                    height: image.height,
                    bitsPerComponent: 8,
                    bytesPerRow: 0,
                    space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
                )
            )
            context.draw(
                image,
                in: CGRect(
                    origin: .zero,
                    size: LookCaptionShadeTests.geometry.screen
                )
            )
            let drawn = LookPicture(
                try #require(context.makeImage()),
                behind: LookCaptionShadeTests.seat
            )
            let shade = try #require(drawn.caption)
            #expect(shade.strength > 0)
            try LookCaptionShadeTests.expectReads(
                drawn.image,
                shade,
                "\(name)"
            )
        }
    }

    /// A file that cannot be decoded leaves the card's ground on screen.
    @Test("a card is measured until its wallpaper is decoded")
    func undecodedWallpaperIsMeasured() {
        let grounds = LookPickerGrounds(
            pause: {},
            measure: { _, _ in { Self.shade } },
            draw: nil
        )
        let folder =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-shade-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = WallpaperLibrary(configDirectory: folder)
        let name = String(repeating: "a", count: 64) + ".png"
        try? FileManager.default.createDirectory(
            at: library.url(of: name).deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? Data("no picture".utf8).write(to: library.url(of: name))
        var look = LookPickerGroundTests.shipped[0]
        look.wallpaper = .all(name)
        let model = LookPickerModel(
            cards: [LookPickerEntry(look: look, kind: .saved)],
            worn: 0,
            settings: TilingSettings(),
            spaceLabels: [],
            pictures: LookPickerPictures(library: library, maxPixels: 8) {
                $0.name(forScreen: 1)
            },
            grounds: grounds
        )
        #expect(model.pictures.shows(model.cards[0], over: model.settings))
        #expect(
            grounds.shade(of: model.cards[0], over: model.settings)
                == Self.shade
        )
    }

    /// A saved look's wallpaper, and the worn one behind Current.
    @Test("a wallpaper in the library is shaded as it is decoded")
    func wallpapersAreShaded() async throws {
        let folder =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-shade-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = WallpaperLibrary(configDirectory: folder)
        let image = try LookCaptionShadeTests.picture(
            CGColor(srgbRed: 0.05, green: 0.15, blue: 0.4, alpha: 1),
            [(LookCaptionShadeTests.spot(0.3), LookCaptionShadeTests.grey(1))]
        )
        let name = try library.add(
            try #require(WallpaperLibrary.encoded(image))
        )
        var settings = TilingSettings()
        settings.lookWallpaper = .all(name)
        var look = LookPickerGroundTests.shipped[0]
        let current = LookPickerEntry(look: look, kind: .current)
        look.wallpaper = .all(name)
        let saved = LookPickerEntry(look: look, kind: .saved)
        let pictures = LookPickerPictures(
            library: library,
            maxPixels: 1440,
            seat: LookCaptionShadeTests.seat,
            pick: { $0.name(forScreen: 1) }
        )
        pictures.prepare([saved, current], over: settings)
        let drawn = await pollUntil {
            pictures.picture(of: saved, over: settings) != nil
        }
        #expect(drawn, "the saved look was never drawn")
        for entry in [saved, current] {
            let drawn = try #require(
                pictures.picture(of: entry, over: settings)
            )
            let shade = try #require(drawn.caption)
            #expect(shade.strength > 0 && !shade.onLight)
            #expect(!entry.standsOnLight(drawn, over: settings))
            try LookCaptionShadeTests.expectReads(drawn.image, shade, entry.id)
        }
    }

    @Test("the picker measures and seats every backdrop")
    func pickerWiresTheShade() throws {
        let folder = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/LookPicker")
        for (file, needle) in [
            (
                "LookPickerController.swift",
                "seat:LookCaptionSeat(Self.geometry(on:screen),"
                    + "hasButton:false)"
            ),
            (
                "LookPickerController+Cards.swift",
                "LookPickerGroundDrawing.shade("
            ),
        ] {
            let source = try SourceScan.strippedSource(
                at: folder.appendingPathComponent(file)
            )
            .filter { !$0.isWhitespace }
            #expect(source.contains(needle), "\(file)")
        }
    }
}

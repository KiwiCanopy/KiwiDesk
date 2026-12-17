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

    /// A saved look's wallpaper, and the worn one behind Current.
    @Test("a wallpaper in the library is shaded as it is decoded")
    func wallpapersAreShaded() async throws {
        let folder = FileManager.default.temporaryDirectory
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
        for _ in 0..<500
        where pictures.picture(of: saved, over: settings) == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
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
                "seat:LookCaptionSeat(Self.geometry(on:screen))"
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

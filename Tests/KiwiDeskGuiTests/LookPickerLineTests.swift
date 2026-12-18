import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The line under a shipped look (#3966): it says that Return keeps the
/// wallpaper, and in every language it stays one line the shade covers.
@Suite("Look picker line (#3966)", .serialized)
@MainActor
struct LookPickerLineTests {
    private static let shipped = LookPickerGroundTests.shipped.map {
        LookPickerEntry(look: $0, kind: .bundled)
    }

    @Test("an unworn shipped look keeps the wallpaper, a worn one is worn")
    func saysWhatReturnKeeps() throws {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        let glass = try #require(Self.shipped.first)
        let about = "KiwiDesk's own look, in Liquid Glass"
        #expect(
            LookPickerText.subtitle(glass, worn: false)
                == "Keeps your wallpaper \u{B7} \(about)"
        )
        #expect(
            LookPickerText.subtitle(glass, worn: true)
                == "Worn now \u{B7} \(about)"
        )
        #expect(
            LookPickerText.spoken(glass, worn: false, position: 2, count: 8)
                == "Glass, Keeps your wallpaper \u{B7} \(about), 2 of 8"
        )
    }

    /// The seat restates the caption's fonts and spacing, so a line
    /// added below them would stand on the bare picture.
    @Test("the laid-out caption stays inside its shade")
    func captionFitsItsSeat() {
        for screen in [
            CGSize(width: 1024, height: 665),
            CGSize(width: 1080, height: 1895),
            CGSize(width: 3440, height: 1415),
        ] {
            let geometry = LookPickerGeometry(screen: screen, menuBar: 24)
            let model = LookPickerModel(
                cards: Self.shipped,
                worn: nil,
                settings: TilingSettings(),
                spaceLabels: []
            )
            let caption = NSHostingView(
                rootView: LookPickerCaption(
                    model: model,
                    pictures: model.pictures,
                    grounds: model.grounds,
                    geometry: geometry
                )
            )
            let height = caption.fittingSize.height
            let seat = LookCaptionSeat(geometry, hasButton: false).text.height
            #expect(height > seat * 0.7 && height <= seat, "\(screen)")
        }
    }

    /// Kiwi 11's mean lies at the limit, and on 1280 x 800 its text went
    /// dark.
    @Test("a shipped look's ink is the same on every screen")
    func inkIsTheDrawings() throws {
        for size in [
            CGSize(width: 1024, height: 665), CGSize(width: 1280, height: 800),
            CGSize(width: 1440, height: 900),
            CGSize(width: 1080, height: 1920),
        ] {
            let geometry = LookPickerGeometry(screen: size, menuBar: 30)
            for look in LookPickerGroundTests.shipped {
                let entry = LookPickerEntry(look: look, kind: .bundled)
                let shade = try #require(
                    LookPickerGroundDrawing.shade(
                        entry,
                        over: TilingSettings(),
                        in: geometry
                    )()
                )
                #expect(
                    shade.onLight == (look.name == "KiwiOS 09"),
                    "\(look.name) \(size)"
                )
            }
        }
    }

    /// A wrapped line pushes the key hint down, and one past the seat
    /// stands beside the shade. 1024 points is the narrowest screen.
    @Test("the line fits one row and its shade in every language")
    func fitsInEveryLanguage() {
        defer { LocalizationManager.shared.select(nil) }
        let font = NSFont.systemFont(ofSize: 15, weight: .medium)
        let seat = LookCaptionSeat(
            LookPickerGeometry(
                screen: CGSize(width: 1024, height: 665),
                menuBar: 24
            ),
            hasButton: false
        )
        for language in LocalizationManager.shared.available {
            LocalizationManager.shared.select(language)
            for entry in Self.shipped {
                for worn in [false, true] {
                    let line = LookPickerText.subtitle(entry, worn: worn)
                    let width = (line as NSString)
                        .size(withAttributes: [.font: font]).width
                    #expect(
                        width <= seat.line.width,
                        "\(language): \(width) \(line)"
                    )
                }
            }
            let current = LookPickerEntry(
                look: Self.shipped[0].look,
                kind: .current
            )
            for hint in [
                LookPickerText.hint(nil, worn: false, naming: false),
                LookPickerText.hint(nil, worn: true, naming: false),
                LookPickerText.hint(nil, worn: false, naming: true),
                LookPickerText.hint(current, worn: true, naming: false),
            ] {
                let width = (hint as NSString)
                    .size(withAttributes: [.font: font]).width
                #expect(
                    width <= seat.hint.width,
                    "\(language): \(width) \(hint)"
                )
            }
        }
    }

    @Test("the inks are the caption's own")
    func inksAreTheThemes() throws {
        for (color, luminance) in [
            (SettingsTheme.lookGround, LookCaptionShade.darkInk),
            (SettingsTheme.plateInk, LookCaptionShade.lightInk),
        ] {
            let rgb = try #require(NSColor(color).usingColorSpace(.sRGB))
            let own = LookCaptionShade.luminance(
                SIMD3(
                    Float(rgb.redComponent),
                    Float(rgb.greenComponent),
                    Float(rgb.blueComponent)
                )
            )
            #expect(abs(own - luminance) < 0.001)
        }
    }
}

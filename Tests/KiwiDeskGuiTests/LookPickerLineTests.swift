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
            )
        )
        for language in LocalizationManager.shared.available {
            LocalizationManager.shared.select(language)
            for entry in Self.shipped {
                for worn in [false, true] {
                    let line = LookPickerText.subtitle(entry, worn: worn)
                    let width = (line as NSString)
                        .size(withAttributes: [.font: font]).width
                    #expect(
                        width <= seat.lines.width,
                        "\(language): \(width) \(line)"
                    )
                }
            }
        }
    }
}

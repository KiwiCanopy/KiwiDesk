import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The place and words of the look picker's wallpaper button.
@Suite("Look picker's wallpaper button, drawn (#3977)", .serialized)
@MainActor
struct LookPickerWallpaperTextTests {
    @Test("the button and its line stand in the shade, inside the screen")
    func insideTheShade() {
        defer { LocalizationManager.shared.select(nil) }
        for screen in [
            CGSize(width: 1024, height: 665),
            CGSize(width: 1512, height: 982),
            CGSize(width: 1080, height: 1920),
            CGSize(width: 3440, height: 1440),
        ] {
            let geometry = LookPickerGeometry(screen: screen, menuBar: 24)
            let entry = LookPickerEntry(
                look: LookPickerGroundTests.shipped[0],
                kind: .bundled,
                ownWallpaper: .saves(as: "Glass 2")
            )
            let plain = LookCaptionSeat(geometry, hasButton: false)
            let seat = LookCaptionSeat(geometry, hasButton: true)
            #expect(seat.text.height > plain.text.height + 40)
            let model = LookPickerModel(
                cards: [entry],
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
            #expect(height <= seat.text.height)
            #expect(height > plain.text.height)
            #expect(geometry.nameTop + height < screen.height, "\(screen)")
        }
    }

    @Test("the button's words fit their shade in every language")
    func wordsFit() {
        defer { LocalizationManager.shared.select(nil) }
        func width(
            _ text: String,
            _ size: CGFloat,
            _ weight: NSFont.Weight = .semibold
        ) -> CGFloat {
            (text as NSString).size(
                withAttributes: [
                    .font: NSFont.systemFont(ofSize: size, weight: weight)
                ]
            ).width
        }
        for language in LocalizationManager.shared.available + ["en"] {
            LocalizationManager.shared.select(language)
            let button = LookPickerText.wearWithWallpaper
            #expect(width(button, 15) < 340, "\(language): \(button)")
            let everyday = LookPickerText.ownWallpaper(
                .saves(as: "Hyprland 12"),
                drawing: false,
                failure: nil
            )
            let name = "Hyprland 12"
            var copy = LookPickerGroundTests.shipped[0]
            copy.name = name
            let there = [OwnWallpaperCopy.wears(copy), .worn(copy)].map {
                LookPickerText.ownWallpaper($0, drawing: false, failure: nil)
            }
            let drawing = LookWallpaperDrawingCue.label
            for line in [everyday, drawing] + there {
                #expect(width(line, 13) < 340, "\(language): \(line)")
            }
            // A failure may shrink, and only its ends leave the rows.
            let room =
                LookCaptionSeat.lineWidth
                / LookPickerWallpaperButton.noteShrink
            for line in [
                LookFailures.drawing, LookFailures.library,
                LookFailures.wallpaper,
            ] {
                #expect(width(line, 13, .medium) < room, "\(language)")
            }
        }
    }

    /// VoiceOver cannot be asked for a card's actions in a test.
    @Test("the card carries the button's action for VoiceOver")
    func spokenAction() throws {
        let row = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/LookPicker/LookPickerRow.swift"
            )
        ).filter { !$0.isWhitespace }
        #expect(
            row.contains(
                "ifmodel.selected?.ownWallpaper!=nil{"
                    + "Button(LookPickerText.wearAndReplace){"
                    + "model.wearWithWallpaper()"
            )
        )
        #expect(
            LookPickerText.wearAndReplace.contains(
                LookPickerText.replacesWallpaper
            )
        )
    }
}

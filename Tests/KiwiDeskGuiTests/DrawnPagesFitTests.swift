import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The parts of Gaps & Borders, KiwiVision and Screens show their words
/// whole at the narrowest column, beside an always-visible scroll bar
/// and in every catalog (#4152 ▸ lane 8c). A row that widens its page is
/// `EveryPageFitsTests`'.
///
/// Main-actor spend: small hosted rows per catalog.
@Suite("Drawn pages' parts fit the narrowest column (#4152)", .serialized)
@MainActor
struct DrawnPagesFitTests {
    private typealias Fixture = DrawnPagesFixture

    /// The measure sees a row too wide.
    @Test("a row wider than the column widens the measured page")
    func measureSeesAnOverflow() {
        let page = ScrollView {
            SettingsPageColumn(spacing: 16) {
                SettingsSection(SettingsCatalog.screens.spacePlacement) {
                    Color.clear.frame(
                        width: PageFit.column + 40,
                        height: 20
                    )
                }
            }
        }
        #expect(PageFit.document(page).width > PageFit.column + 20)
    }

    /// The drawer starts shut, so its rows are measured alone.
    @Test("a fingerprint row fits its card")
    func fingerprintsFit() {
        let section = ScreensSection(model: Fixture.model())
        for display in Fixture.displays {
            let width = PageFit.natural(section.fingerprintRow(display))
            #expect(width > 60 && width <= PageFit.interior, "\(width)")
        }
    }

    /// The button's words are whole under the sentence.
    @Test("a waiting pin's button fits its card in any catalog")
    func waitingPinsFit() {
        defer { LocalizationManager.shared.select("en") }
        let section = ScreensSection(model: Fixture.model())
        let pin = OrphanPin(space: "mail", fingerprint: "", number: 4)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let sentence = ScreensSection.orphanSentence(pin)
            // Both on one line: the sentence is the wider by far.
            let row = PageFit.natural(section.orphanRow(pin))
            let text = PageFit.natural(Text(sentence).font(.callout))
            #expect(abs(row - text) < 1, "\(code): \(row), \(text)")
            let button = PageFit.natural(
                Button(section.followMain) {}.settingsActionButton()
            )
            #expect(button > 60 && button <= PageFit.interior, "\(code)")
        }
    }

    /// A row that follows Default halves its line between label and
    /// value; the label wraps there, so its widest word is what fits.
    @Test("a lens row's label shows every word in any catalog")
    func overrideLabelsFit() throws {
        defer { LocalizationManager.shared.select("en") }
        let inset = SettingsMetrics.overrideRowInset
        let line =
            PageFit.interior - inset * 3 - SettingsMetrics.overrideStateColumn
        let help = PageFit.natural(HelpButton(explanation: "", subject: nil))
        let room = (line - 8) / 2 - help - 4
        #expect(room > 80)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for row in [
                SettingsCatalog.kiwiVision.dim,
                SettingsCatalog.kiwiVision.blur,
                SettingsCatalog.kiwiVision.clearApp,
                SettingsCatalog.kiwiVision.clearWallpaper,
                SettingsCatalog.kiwiVision.focusedFill,
                SettingsCatalog.kiwiVision.appearance,
            ] {
                // `.byWords`: Japanese and Chinese wrap without spaces.
                var words: [String] = []
                row.text.enumerateSubstrings(
                    in: row.text.startIndex...,
                    options: .byWords
                ) { word, _, _, _ in words += [word].compactMap { $0 } }
                #expect(!words.isEmpty, "\(code)")
                for word in words {
                    let drawn = PageFit.natural(Text(word))
                    #expect(drawn > 0 && drawn <= room, "\(code): \(word)")
                }
            }
        }
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/SpaceOverrides/"
                        + "OverrideControls.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            source.contains(
                "Text(inherited.label)"
                    + ".fixedSize(horizontal:false,vertical:true)"
            )
        )
    }

    /// Corners stands on the label column, Maximize under its label.
    @Test("both choice strips show every word in any catalog")
    func stripsFit() {
        defer { LocalizationManager.shared.select("en") }
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let corners = ChoiceStripRow(
                label: "",
                selection: .constant(BorderStyle.CornerStyle.rounded),
                options: BordersCard.corners
            )
            let maximize = ChoiceStripRow(
                label: "",
                selection: .constant(VisionMaximize.off),
                options: KiwiVisionMaximizeRow.options
            )
            #expect(!corners.isStacked && maximize.isStacked)
            for (width, room) in [
                (
                    PageFit.natural(corners.strip),
                    // 8: `HStackLayout`'s spacing in `SettingsRowShape`.
                    PageFit.interior - SettingsMetrics.labelColumn - 8
                ),
                (PageFit.natural(maximize.strip), PageFit.interior),
            ] {
                #expect(width > 60, "\(code) measured nothing")
                #expect(width <= room, "\(code): \(width) in \(room)")
            }
        }
    }
}

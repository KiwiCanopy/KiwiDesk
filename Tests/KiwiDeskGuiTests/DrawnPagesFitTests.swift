import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Gaps & Borders, KiwiVision and Screens fit the 600 pt goal's
/// column beside an always-visible scroll bar, in every catalog
/// (#4152 ▸ lane 8c). It sees a row that widens the page; a word cut
/// inside its row is the parts' tests' below.
///
/// Main-actor spend: four pages mounted per catalog, each settled by
/// a short run-loop spin.
@Suite("Drawn pages fit the goal's column (#4152)", .serialized)
@MainActor
struct DrawnPagesFitTests {
    private typealias Fixture = DrawnPagesFixture

    @Test("no row widens its page in any catalog")
    func pagesFit() {
        defer { LocalizationManager.shared.select("en") }
        #expect(Fixture.codes.count >= 11)
        for code in Fixture.codes {
            LocalizationManager.shared.select(code)
            let model = Fixture.model()
            // Off, so both `NeedsCaption`s draw too.
            model.config.settings.borderStyle.enabled = false
            model.setAppWide {
                $0.visionDim = 0
                $0.visionBlur = false
            }
            check(code, "gaps", GapsAndBordersSection(model: model))
            check(code, "vision", KiwiVisionSection(model: model))
            model.nav.kiwiVisionLens = Fixture.lens
            check(code, "lens", KiwiVisionSection(model: model))
            check(code, "screens", ScreensSection(model: model))
        }
    }

    /// The measure sees a row too wide, or `pagesFit` proves nothing.
    @Test("a row wider than the column widens the measured page")
    func measureSeesAnOverflow() {
        let page = ScrollView {
            SettingsPageColumn(spacing: 16) {
                Color.clear.frame(width: Fixture.column + 40, height: 20)
            }
        }
        #expect(Fixture.document(page).width > Fixture.column + 20)
    }

    /// The drawer starts shut, so its rows are measured alone.
    @Test("a fingerprint row fits its card")
    func fingerprintsFit() {
        let section = ScreensSection(model: Fixture.model())
        for display in Fixture.displays {
            let width = Fixture.natural(section.fingerprintRow(display))
            #expect(width > 60 && width <= Fixture.interior, "\(width)")
        }
    }

    /// Corners stands on the label column, Maximize under its label.
    @Test("both choice strips show every word in any catalog")
    func stripsFit() {
        defer { LocalizationManager.shared.select("en") }
        for code in Fixture.codes {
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
                    Fixture.natural(corners.strip),
                    // 8: `HStackLayout`'s spacing in `SettingsRowShape`.
                    Fixture.interior - SettingsMetrics.labelColumn - 8
                ),
                (Fixture.natural(maximize.strip), Fixture.interior),
            ] {
                #expect(width > 60, "\(code) measured nothing")
                #expect(width <= room, "\(code): \(width) in \(room)")
            }
        }
    }

    private func check(_ code: String, _ name: String, _ page: some View) {
        let size = Fixture.document(page)
        #expect(size.height > 400, "\(code) \(name) drew nothing")
        #expect(
            size.width <= Fixture.column + 0.5,
            "\(code) \(name): \(size.width) in \(Fixture.column)"
        )
    }
}

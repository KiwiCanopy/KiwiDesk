import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// App Rules, Profiles, General, AI and Mac Checklist fit the 600 pt
/// goal's column beside an always-visible scroll bar, in every catalog
/// (#4152 ▸ lane 8d). It sees a row that widens the page; a word cut
/// inside its row is the parts' tests'.
///
/// Main-actor spend: five pages mounted per catalog, each settled by a
/// short run-loop spin.
@Suite("List pages fit the goal's column (#4152)", .serialized)
@MainActor
struct ListPagesFitTests {
    private typealias Fixture = ListPagesFixture

    @Test("no row widens its page in any catalog")
    func pagesFit() throws {
        defer { LocalizationManager.shared.select("en") }
        #expect(Fixture.codes.count >= 11)
        let rules = try Fixture.rules()
        #expect(rules.offersReachColumn, "the fixture offers no reach")
        let profiles = Fixture.profiles()
        let general = try Fixture.general()
        let checklist = Fixture.checklist()
        #expect(checklist.screenShift.openOffer != nil)
        for code in Fixture.codes {
            LocalizationManager.shared.select(code)
            check(code, "rules", AppRulesSection(model: rules))
            check(code, "profiles", ProfilesSection(model: profiles))
            check(code, "general", GeneralSection(model: general))
            check(code, "ai", AISection())
            check(code, "checklist", MacChecklistSection(model: checklist))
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

    /// A drawer starts shut, so its rows are measured alone.
    @Test("the shut drawers' rows fit their card in any catalog")
    func drawerRowsFit() {
        defer { LocalizationManager.shared.select("en") }
        let model = Fixture.profiles()
        let desktops = DesktopsGroup(model: model)
        let gone = DesktopRow(
            key: DesktopBindingFixture.gone,
            number: 12,
            isDormant: true,
            screen: "LG UltraFine Ergo Display (Left)",
            binding: nil
        )
        for code in Fixture.codes {
            LocalizationManager.shared.select(code)
            let rows = VStack(alignment: .leading) {
                desktops.desktopBlock(gone, count: 3, leads: true)
                desktops.orphanRow(gone, profile: "An old profile")
            }
            let page = ScrollView { rows.padding(.horizontal, inset) }
            let size = Fixture.document(page)
            #expect(size.height > 60, "\(code) drew nothing")
            #expect(size.width <= Fixture.column + 0.5, "\(code)")
        }
    }

    /// Appearance stands under its label, whole in its card.
    @Test("the Appearance strip shows every word in any catalog")
    func appearanceFits() throws {
        defer { LocalizationManager.shared.select("en") }
        for code in Fixture.codes {
            LocalizationManager.shared.select(code)
            let row = ChoiceStripRow(
                label: "",
                selection: .constant(AppearanceChoice.system),
                options: AppearanceChoice.allCases.map { ($0.label, $0) }
            )
            #expect(row.isStacked)
            let width = Fixture.natural(row.strip)
            #expect(width > 60, "\(code) measured nothing")
            #expect(width <= ListPagesFixture.interior, "\(code): \(width)")
        }
        let general = try Self.source("Sections/GeneralSection.swift")
        #expect(
            general.contains(
                "ChoiceStripRow(label:L(\"general.appearance\","
            )
        )
    }

    /// A name's words wrap under each other; nothing cuts them.
    @Test("setup names wrap, chips flow, badges stand under the name")
    func profileRowsWrap() throws {
        let known = try Self.source(
            "Components/Profiles/KnownSetupsGroup.swift"
        )
        #expect(!known.contains(".lineLimit(1)"))
        let setups = try Self.source(
            "Sections/ProfilesSection+ScreenSetups.swift"
        )
        #expect(setups.contains("}else{FlowLayout(spacing:4){if"))
        let desktops = try Self.source(
            "Components/Profiles/DesktopsGroup+Row.swift"
        )
        #expect(
            desktops.contains(
                "ifletscreen=row.screen{Text(model.screenWords(named:"
                    + "screen)).font(.caption).foregroundStyle(.secondary)}"
                    + "letbadges=badges(row)if!badges.isEmpty{"
                    + "FlowLayout(spacing:4){ForEach(badges"
            )
        )
    }

    /// The offer's button stands under its sentences, whatever their
    /// length (#4152).
    @Test("the arrangement's button stands under its text")
    func offerButtonBelow() throws {
        let row = try Self.source(
            "Components/MacChecklist/ScreenShiftChecklistRow.swift"
        )
        #expect(
            row.contains(
                "VStack(alignment:.leading,spacing:8){ScreenShiftSentences("
                    + "offer:offer,state:state)"
                    + ".accessibilityValue(spoken(kept:kept))"
                    + "Button(ScreenShiftText.button(offer))"
            )
        )
    }

    private var inset: CGFloat {
        SettingsMetrics.paneInset + SettingsMetrics.sectionPlateInset
    }

    static func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        ).filter { !$0.isWhitespace }
    }

    private func check(_ code: String, _ name: String, _ page: some View) {
        let size = Fixture.document(page)
        #expect(size.height > 300, "\(code) \(name) drew nothing")
        #expect(
            size.width <= Fixture.column + 0.5,
            "\(code) \(name): \(size.width) in \(Fixture.column)"
        )
    }
}

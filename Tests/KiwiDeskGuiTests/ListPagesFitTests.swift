import AppKit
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
        #expect(PageFit.codes.count >= 11)
        let rules = try Fixture.rules()
        #expect(rules.offersReachColumn, "the fixture offers no reach")
        let profiles = Fixture.profiles()
        // One known count: Make Default is a link, not a menu.
        let one = Fixture.profiles()
        one.profiles.summaries = [
            Fixture.summary("Travel", [1], [["Built-in:1x1"]], [])
        ]
        let general = try Fixture.general()
        let checklist = Fixture.checklist()
        #expect(checklist.screenShift.openOffer != nil)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            check(code, "rules", AppRulesSection(model: rules))
            check(code, "profiles", ProfilesSection(model: profiles))
            check(code, "one profile", ProfilesSection(model: one))
            check(code, "general", GeneralSection(model: general))
            let catalog = SettingsCatalog.self
            check(
                code,
                "general, files open",
                GeneralSection(model: general).environment(
                    \.settingsRevealTarget,
                    catalog.general.generalAdvanced.children.configFile.id
                ),
                past: GeneralSection(model: general)
            )
            check(
                code,
                "profiles, setups open",
                ProfilesSection(model: profiles).environment(
                    \.settingsRevealTarget,
                    catalog.profiles.knownSetups.children.forget.id
                ),
                past: ProfilesSection(model: profiles)
            )
            check(code, "ai", AISection())
            check(code, "checklist", MacChecklistSection(model: checklist))
        }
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
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let rows = VStack(alignment: .leading) {
                desktops.desktopBlock(gone, count: 3, leads: true)
                desktops.orphanRow(gone, profile: "An old profile")
            }
            let page = ScrollView { rows.padding(.horizontal, inset) }
            let size = PageFit.document(page)
            #expect(size.height > 60, "\(code) drew nothing")
            #expect(size.width <= PageFit.column + 0.5, "\(code)")
        }
    }

    /// Appearance stands under its label, whole in its card.
    @Test("the Appearance strip shows every word in any catalog")
    func appearanceFits() throws {
        defer { LocalizationManager.shared.select("en") }
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let row = ChoiceStripRow(
                label: "",
                selection: .constant(AppearanceChoice.system),
                options: AppearanceChoice.allCases.map { ($0.label, $0) }
            )
            #expect(row.isStacked)
            let width = PageFit.natural(row.strip)
            #expect(width > 60, "\(code) measured nothing")
            #expect(width <= PageFit.interior, "\(code): \(width)")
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
        #expect(
            setups.contains("}else{FlowLayout(spacing:4,centersLines:true){if")
        )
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

    /// A squeezed button never widens the page, so `pagesFit` sees the
    /// two rows with more than one control only while they keep their
    /// own size (#4152).
    @Test("General's rows of two controls never squeeze a button")
    func fileButtonsKeepTheirWords() throws {
        let log = try Self.source("Sections/GeneralSection+LogExport.swift")
        #expect(log.contains(",stacks:true){HStack(spacing:6){Picker("))
        #expect(
            log.contains(
                ".accessibilityHidden(!model.isExportingLog)}.fixedSize()}"
            )
        )
        let general = try Self.source("Sections/GeneralSection.swift")
        #expect(general.contains("editLuaButton}.fixedSize()}"))
    }

    /// Items of unlike height share a line's middle where asked.
    @Test("a flow line centres its items only where asked")
    func flowCentres() {
        for (centres, top) in [(true, CGFloat(10)), (false, 0)] {
            var frame = CGRect.null
            let flow = FlowLayout(spacing: 4, centersLines: centres) {
                Color.clear.frame(width: 20, height: 30)
                Color.clear.frame(width: 20, height: 10)
                    .onGeometryChange(for: CGRect.self) {
                        $0.frame(in: .named("flow"))
                    } action: {
                        frame = $0
                    }
            }
            .coordinateSpace(.named("flow"))
            let host = NSHostingView(rootView: flow)
            host.frame = CGRect(x: 0, y: 0, width: 100, height: 30)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            #expect(frame.minY == top, "\(centres)")
        }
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

    /// With `past`, the page also outgrows that one: its drawer opened.
    private func check(
        _ code: String,
        _ name: String,
        _ page: some View,
        past shut: some View
    ) {
        check(code, name, page)
        let grown = PageFit.document(page).height
        let closed = PageFit.document(shut).height
        #expect(grown > closed + 40, "\(code) \(name) stayed shut")
    }

    private func check(_ code: String, _ name: String, _ page: some View) {
        let size = PageFit.document(page)
        #expect(size.height > 300, "\(code) \(name) drew nothing")
        #expect(
            size.width <= PageFit.column + 0.5,
            "\(code) \(name): \(size.width) in \(PageFit.column)"
        )
    }
}

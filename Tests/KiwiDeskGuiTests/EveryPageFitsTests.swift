import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What lets the Settings window go down to 600 pt: every page, with
/// every drawer open, stays in the column that window leaves, beside an
/// always-visible scroll bar and in every catalog (#4152 ▸ lane 8e).
/// It sees a row that widens the page; a word cut inside its row is the
/// parts' tests'.
///
/// Main-actor spend: every page mounted once per catalog, each settled
/// by short run-loop spins.
@Suite("Every page fits the narrowest window (#4152)", .serialized)
@MainActor
struct EveryPageFitsTests {
    /// Drawers these models leave empty or draw open already.
    static let quiet: Set<String> = []

    static func models() throws -> [SettingsDestination: SettingsModel] {
        let spaces = LineupFixture.model([
            LineupFixture.lineup("Work", [LineupFixture.left: "1"])
        ])
        spaces.nav.openSpace = "1"
        let drawn = DrawnPagesFixture.model()
        // Three profiles, so every rule and shortcut offers its button.
        let lists = try ListPagesFixture.rules()
        var out: [SettingsDestination: SettingsModel] = [:]
        for page in SettingsDestination.allCases {
            switch page {
            case .spaces, .layoutDefaults: out[page] = spaces
            case .screens, .gapsAndBorders, .kiwiVision, .bars, .looks:
                out[page] = drawn
            case .shortcuts, .mouseTrackpad, .kiwiHub, .appRules, .ai:
                out[page] = lists
            case .profiles: out[page] = ListPagesFixture.profiles()
            case .general: out[page] = try ListPagesFixture.general()
            case .macChecklist: out[page] = ListPagesFixture.checklist()
            }
        }
        return out
    }

    @Test("every page keeps to its column, every drawer open")
    func pagesFit() throws {
        defer { LocalizationManager.shared.select("en") }
        #expect(PageFit.codes.count >= 11)
        let models = try Self.models()
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            var shut: Set<String> = []
            for page in SettingsDestination.allCases {
                let model = try #require(models[page])
                let walk = SettingsPageWalk(
                    page,
                    model: model,
                    width: PageFit.column
                )
                defer { walk.close() }
                shut.formUnion(walk.openDrawers())
                let size = walk.document
                #expect(size.height > 300, "\(code) \(page) drew nothing")
                #expect(
                    size.width <= PageFit.column + 0.5,
                    "\(code) \(page): \(size.width)"
                )
                #expect(
                    walk.leastWidth <= PageFit.column + 0.5,
                    "\(code) \(page) asks \(walk.leastWidth)"
                )
            }
            #expect(shut == Self.quiet, "\(code)")
        }
    }

    /// Simple draws no sidebar, so its page has the window's width.
    /// Each card is asked alone: the page's fixed column hides one
    /// that is too wide.
    @Test("Simple's cards fit the narrowest window")
    func simpleFits() throws {
        defer { LocalizationManager.shared.select("en") }
        let model = DrawnPagesFixture.model()
        let checklist = ListPagesFixture.checklist()
        let width =
            SettingsShellWidth.minimum - LegacyScrollerGutter.width
            - 2 * SimpleScreen.sideRoom
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let cards: [(String, AnyView)] = [
                ("keys", AnyView(SimpleKiwiHubKeys(model: model))),
                ("look", AnyView(SimpleLookCard(model: model))),
                ("speed", AnyView(SimpleAnimationsCard(model: model))),
                ("spaces", AnyView(SimpleSpacesCard(model: model))),
                ("apps", AnyView(SimpleShortcutCards(model: model))),
                ("checklist", AnyView(SimpleMacChecklist(model: checklist))),
                ("support", AnyView(HomeSupportStrip(model: model))),
            ]
            for (name, card) in cards {
                let size = NSHostingController(
                    rootView: card.environmentObject(
                        LocalizationManager.shared
                    )
                )
                .sizeThatFits(in: CGSize(width: width, height: 9000))
                #expect(size.height > 20, "\(code) \(name) drew nothing")
                #expect(
                    size.width <= width + 0.5,
                    "\(code) \(name): \(size.width) in \(width)"
                )
            }
        }
    }

    /// The walk sees a page too wide, or `pagesFit` proves nothing.
    @Test("a column too narrow for a page shows in the walk")
    func walkSeesAnOverflow() throws {
        LocalizationManager.shared.select("en")
        let model = try #require(try Self.models()[.shortcuts])
        let walk = SettingsPageWalk(.shortcuts, model: model, width: 260)
        defer { walk.close() }
        #expect(walk.document.width > 262)
    }
}

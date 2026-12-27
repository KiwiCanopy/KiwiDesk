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
    /// What opening adds nothing to, by scene, since the page draws it
    /// open or not at all: a mixed gap and an app to tile hold their
    /// drawers open, the live preview stays open from the first layout
    /// on, Built-in's Layers is a plain card, and Personal
    /// draws neither of its two.
    static let quiet: [String: Set<String>] = [
        "gapsAndBorders": ["gaps.per_edge"],
        "appRules": ["app_rules.tile_exceptions"],
        "shortcuts builtIn": ["shortcuts.section.layers"],
        "shortcuts personal": [
            "shortcuts.section.layers", "shortcuts.section.modifier_keys",
        ],
    ].merging(
        LayoutMode.allCases.dropFirst().map {
            ("layoutDefaults \($0)", ["layout_defaults.live_preview"])
        }
    ) { old, _ in old }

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

    /// A page in one of its states. A page with more than one part or
    /// card to pick is walked in each.
    struct Scene {
        let name: String
        let page: SettingsDestination
        let model: SettingsModel
        var prepare: @MainActor () -> Void = {}
    }

    static func scenes() throws -> [Scene] {
        let models = try Self.models()
        var out: [Scene] = []
        for page in SettingsDestination.allCases {
            let model = try #require(models[page])
            switch page {
            case .layoutDefaults:
                for mode in LayoutMode.allCases {
                    out.append(
                        Scene(
                            name: "\(page) \(mode)",
                            page: page,
                            model: model
                        ) {
                            model.nav.layoutModeTab = mode
                            // Opened once, then arrived at open, which costs
                            // no second layout.
                            model.layoutPreviewOpen =
                                mode != LayoutMode.allCases.first
                        }
                    )
                }
            case .shortcuts:
                let id = try Self.addLuaBinding(to: model)
                for part in ShortcutsSegment.allCases {
                    out.append(
                        Scene(
                            name: "\(page) \(part)",
                            page: page,
                            model: model
                        ) {
                            model.nav.shortcutsSegment = part
                            if part == .personal { model.openLuaWell(id) }
                        }
                    )
                }
            case .kiwiVision:
                for lens in [nil, DrawnPagesFixture.lens] {
                    out.append(
                        Scene(
                            name: "\(page) \(lens ?? "Default")",
                            page: page,
                            model: model
                        ) { model.nav.kiwiVisionLens = lens }
                    )
                }
            default:
                out.append(Scene(name: "\(page)", page: page, model: model))
            }
        }
        return out
    }

    private static func addLuaBinding(to model: SettingsModel) throws -> UUID {
        let binding = KeyBinding(
            combo: "lctrl+lalt+lcmd+lshift+h",
            lua: "KiwiDesk.reload_config(); KiwiDesk.focus(\"left\")",
            kind: .custom,
            desc: "Reload the config and go left"
        )
        let layer = try #require(
            model.config.layers.firstIndex { $0.name == KeyLayer.defaultName }
        )
        model.config.layers[layer].bindings.append(binding)
        return binding.id
    }

    @Test("every page keeps to its column, every drawer open")
    func pagesFit() throws {
        defer { LocalizationManager.shared.select("en") }
        #expect(PageFit.codes.count >= 11)
        for code in PageFit.codes {
            // New models each time: one remembers its open drawers. Made
            // before the language is picked, since a model picks its own.
            let scenes = try Self.scenes()
            LocalizationManager.shared.select(code)
            for scene in scenes {
                let name = scene.name
                scene.prepare()
                let walk = SettingsPageWalk(
                    scene.page,
                    model: scene.model,
                    width: PageFit.column
                )
                defer { walk.close() }
                // Whether a drawer adds anything is no catalog's matter,
                // so English alone asks the quiet ones.
                let quiet = Self.quiet[name, default: []]
                let shut = walk.openDrawers(
                    skipping: code == "en" ? [] : quiet
                )
                let size = walk.document
                #expect(
                    LocalizationManager.shared.selection == code,
                    "\(name) was not measured in \(code)"
                )
                #expect(size.height > 200, "\(code) \(name) drew nothing")
                #expect(
                    size.width <= PageFit.column + 0.5,
                    "\(code) \(name): \(size.width)"
                )
                #expect(shut == (code == "en" ? quiet : []), "\(code) \(name)")
            }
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

    /// The Lua editor draws no sidebar either; its button keeps its
    /// words and the sentence wraps beside it.
    @Test("the Lua editor's header fits the narrowest window")
    func luaEditorFits() {
        defer { LocalizationManager.shared.select("en") }
        let model = makeTestModel()
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for forced in [false, true] {
                model.forcedLuaEditor = forced
                let size = NSHostingController(
                    rootView: LuaEditorTab(model: model)
                        .environmentObject(LocalizationManager.shared)
                )
                .sizeThatFits(
                    in: CGSize(width: SettingsShellWidth.minimum, height: 400)
                )
                #expect(size.height > 60, "\(code) drew nothing")
                #expect(size.width <= SettingsShellWidth.minimum, "\(code)")
            }
        }
    }

    /// The walk sees a page too wide, or `pagesFit` proves nothing.
    @Test("a column too narrow for a page shows in the walk")
    func walkSeesAnOverflow() throws {
        LocalizationManager.shared.select("en")
        let model = try #require(try Self.models()[.bars])
        let walk = SettingsPageWalk(.bars, model: model, width: 260)
        defer { walk.close() }
        #expect(walk.document.width > 262)
    }
}

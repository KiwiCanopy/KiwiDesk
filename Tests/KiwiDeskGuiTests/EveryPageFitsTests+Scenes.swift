import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The pages `EveryPageFitsTests` walks, each in the states that draw
/// different rows.
extension EveryPageFitsTests {
    /// What opening adds nothing to, by scene, since the page draws it
    /// open or not at all: a mixed gap and an app to tile hold their
    /// drawers open, the live preview stays open from the first layout
    /// on, Built-in's Layers is a plain card, and Personal
    /// draws neither of its two.
    static let quiet: [String: Set<String>] = [
        "gapsAndBorders": ["gaps.per_edge"],
        "gapsAndBorders ring off": ["gaps.per_edge"],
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
        #expect(
            models[.appRules]?.offersReachColumn == true,
            "the fixture offers no reach"
        )
        #expect(models[.macChecklist]?.screenShift.openOffer != nil)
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
                // Bound, so both drawers a search cannot open are
                // open on arrival.
                #expect(ShortcutsGates(config: model.config).trackInUse)
                #expect(
                    MacOSDesktopsGroup.movesHaveRows(
                        .ofDraft(model, layer: KeyLayer.defaultName)
                    )
                )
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
            case .gapsAndBorders:
                for on in [false, true] {
                    out.append(
                        Scene(
                            name: on ? "\(page)" : "\(page) ring off",
                            page: page,
                            model: model
                        ) { model.config.settings.borderStyle.enabled = on }
                    )
                }
            case .profiles:
                // A bound Desktop opens the card, which no search does.
                model.config.profileBindings[DesktopBindingFixture.live] =
                    DesktopBinding(
                        entries: [
                            .init(
                                id: .legacy(name: "Reading corner"),
                                name: "Reading corner",
                                count: 1
                            )
                        ],
                        desktop: 1
                    )
                // One known count: Make Default is a link, not a menu.
                let one = ListPagesFixture.profiles()
                one.profiles.summaries = [
                    ListPagesFixture.summary(
                        "Travel",
                        [1],
                        [["Built-in:1x1"]],
                        []
                    )
                ]
                out.append(Scene(name: "\(page)", page: page, model: model))
                out.append(Scene(name: "\(page) one", page: page, model: one))
            case .bars:
                // With a screen picked its rows say what they follow.
                let scope = try #require(model.screenScopes.last?.id)
                for picked in [nil, scope] {
                    out.append(
                        Scene(
                            name: picked == nil ? "\(page)" : "\(page) screen",
                            page: page,
                            model: model
                        ) { model.nav.barsScope = picked }
                    )
                }
            case .kiwiVision:
                for lens in [nil, DrawnPagesFixture.lens] {
                    out.append(
                        Scene(
                            name: "\(page) \(lens ?? "Default")",
                            page: page,
                            model: model
                        ) {
                            // Off, so what needs a dim says so.
                            model.setAppWide {
                                $0.visionDim = 0
                                $0.visionBlur = false
                            }
                            model.nav.kiwiVisionLens = lens
                        }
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
        let track = try #require(KeybindingCatalog.trackRows.first)
        let move = try #require(
            KeybindingCatalog.moveToDesktopRows([2]).first
        )
        model.config.layers[layer].bindings.append(binding)
        for (key, row) in [("j", track), ("k", move)] {
            model.config.layers[layer].bindings.append(
                KeyBinding(
                    combo: "lctrl+lalt+lcmd+lshift+" + key,
                    lua: row.lua,
                    kind: .navigation,
                    desc: row.label
                )
            )
        }
        return binding.id
    }
}

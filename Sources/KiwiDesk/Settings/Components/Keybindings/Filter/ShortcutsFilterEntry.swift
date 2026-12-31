import Foundation
import KiwiDeskCore

/// One row of the Shortcuts page as the filter reads it: its names,
/// its chord, and the titles standing over it, any of which keeps
/// the row when it matches (#4152).
struct ShortcutsFilterEntry: Equatable {
    let id: String
    let part: ShortcutsPagePart
    var key: SettingKey?
    let names: [String]
    var combo: KeyCombo?
    var titles: [String] = []
    /// An add row is drawn like any other and counts as no match.
    var counts = true
    /// A binding's own row, whose id is the binding's.
    var isBinding = false

    func matches(_ query: ShortcutQuery) -> Bool {
        query.matches(names: names, combo: combo)
            || titles.contains { query.matches(names: [$0], combo: nil) }
    }

    /// Ids of the rows no command, binding or census key names.
    static let addApplication = "shortcuts.filter.add_application"
    static let addAppleShortcut = "shortcuts.filter.add_apple_shortcut"
    static let addSequence = "shortcuts.filter.add_sequence"
    static let addLua = "shortcuts.filter.add_lua"
    static let addPocketApp = "shortcuts.filter.add_pocket_app"
    static let defaults = "shortcuts.filter.defaults"
    static let layerOffer = "shortcuts.filter.layer_offer"
}

/// Every row the page can draw for `bindings`, unfiltered. Census
/// rows come from the census, so a new key joins by its placement.
@MainActor
struct ShortcutsFilterRows {
    let expander: ShortcutsFamilyRows
    let bindings: [KeyBinding]
    let layersExist: Bool
    let restoresDefaults: Bool
    let drawsDesktopCue: Bool

    static func of(
        _ model: SettingsModel,
        expander: ShortcutsFamilyRows,
        bindings: [KeyBinding],
        layer: String
    ) -> Self {
        Self(
            expander: expander,
            bindings: bindings,
            layersExist: ShortcutsGates(config: model.config).layersExist,
            restoresDefaults: layer == KeyLayer.defaultName,
            drawsDesktopCue: MacOSDesktopsGroup.drawsCue(model, expander)
        )
    }

    var all: [ShortcutsFilterEntry] {
        census + pocketApps + defaultsRow + inactive + layerOffer
            + personal
    }

    // MARK: - Built-in

    /// The keys a card draws by its own list, whose entries are the
    /// lists below, or on another surface of the page.
    static var ownLists: Set<SettingKey> {
        [
            .shortcuts(.pocketApps), .shortcuts(.openApplications),
            .shortcuts(.advanced), .shortcuts(.import),
            .shortcuts(.restoreDefaults), .shortcuts(.layers),
            .shortcuts(.layersIcon), .shortcuts(.layersReach),
            .shortcuts(.kiwiHubNavigationKeys),
            .shortcuts(.kiwiHubWindowRules),
        ]
    }

    private var census: [ShortcutsFilterEntry] {
        let own = Self.ownLists
        return SettingKey.allCases.flatMap {
            key -> [ShortcutsFilterEntry] in
            guard let area = key.placement.area,
                SettingsDestination(area: area) == .shortcuts,
                !own.contains(key),
                key != .shortcuts(.desktopCue) || drawsDesktopCue,
                let part = key.placement.container.flatMap(
                    ShortcutsPagePart.init(_:)
                )
            else { return [] }
            let titles = Self.titles(over: key, in: part)
            guard expander.rows(for: key) != nil else {
                return [
                    ShortcutsFilterEntry(
                        id: key.id,
                        part: part,
                        key: key,
                        names: [SettingsCensusLabel.label(for: key)]
                            .compactMap { $0 },
                        titles: titles
                    )
                ]
            }
            // Under the key that mounts them: a run's leader draws its
            // followers' rows too.
            return expander.renderedRows(for: key).map {
                entry($0, part, key: key, titles: titles)
            }
        }
    }

    private func entry(
        _ command: NavCommand,
        _ part: ShortcutsPagePart,
        key: SettingKey? = nil,
        titles: [String]
    ) -> ShortcutsFilterEntry {
        ShortcutsFilterEntry(
            id: command.lua,
            part: part,
            key: key,
            names: [command.resolvedLabel],
            combo: bindings.first {
                $0.kind == .navigation && command.runs($0.lua)
            }
            .flatMap { KeyCombo.parse($0.combo) },
            titles: titles
        )
    }

    /// The card's title, then the sub-heading or drawer title the
    /// row stands under.
    static func titles(
        over key: SettingKey,
        in part: ShortcutsPagePart
    ) -> [String] {
        let catalog = SettingsCatalog.shortcuts
        let order = ShortcutsRowOrder.self
        let inner: [([SettingKey], String)] = [
            (order.kiwiHubAtRest, catalog.kiwiHubKeys.text),
            (order.showHideKiwiDesk, L("app.name", "KiwiDesk")),
            (order.kiwishelfAtRest, catalog.kiwishelfKeys.text),
            (order.kiwiVisionAtRest, catalog.kiwiVisionKeys.text),
            (
                order.moveWindowsTrackFamilies,
                catalog.moveWindowsTracks.control.text
            ),
            (
                [.shortcuts(.spaceHistory), .shortcuts(.spaceHistoryStep)],
                SpaceHistoryWords.title
            ),
            (order.macosDesktopsMore, catalog.desktopMoves.control.text),
            (TilingOffBlock.keys, TilingOffWords.title),
        ]
        let run = order.interleavedRuns.first { $0.contains(key) }?.first
        return [part.title]
            + [ShortcutsFamilyHeading.title(for: run ?? key)]
            .compactMap { $0 }
            + inner.filter { $0.0.contains(key) }.map(\.1)
    }

    private var pocketApps: [ShortcutsFilterEntry] {
        let titles = [ShortcutsPagePart.pocket.title]
        return bindings.filter(PocketAppRows.isPocketApp).map {
            row($0, .pocket, [PocketAppRows.name($0)])
        } + [
            add(
                ShortcutsFilterEntry.addPocketApp,
                .pocket,
                PocketAppRows.addLabel,
                titles
            )
        ]
    }

    private var defaultsRow: [ShortcutsFilterEntry] {
        guard restoresDefaults else { return [] }
        return [
            add(
                ShortcutsFilterEntry.defaults,
                .defaultShortcuts,
                DefaultShortcutsRow.title,
                []
            )
        ]
    }

    private var inactive: [ShortcutsFilterEntry] {
        OrphanedShortcuts.commands(
            bindings: bindings,
            spaces: expander.liveSpaces,
            layers: expander.layerNames,
            lineups: expander.lineups
        ).map {
            entry($0, .inactive, titles: [ShortcutsPagePart.inactive.title])
        }
    }

    // MARK: - Personal

    private var layerOffer: [ShortcutsFilterEntry] {
        guard !layersExist else { return [] }
        return [
            add(
                ShortcutsFilterEntry.layerOffer,
                .layers,
                ShortcutsPagePart.layers.title,
                []
            )
        ]
    }

    private var personal: [ShortcutsFilterEntry] {
        bindings.compactMap { binding in
            let part = ShortcutsPagePart.owner(of: binding)
            switch part {
            case .openApplications:
                return row(
                    binding,
                    part,
                    [
                        ApplicationsGroup.appName(binding),
                        ApplicationsGroup.actionLabel(
                            ApplicationsGroup.action(binding)
                        ),
                    ]
                )
            case .appleShortcuts:
                let name = AppleShortcutAction.name(from: binding.lua)
                return row(binding, part, [name ?? binding.desc])
            case .keySequences:
                return row(binding, part, [binding.label])
            case .luaBindings:
                return row(binding, part, [binding.desc])
            default:
                // A navigation row, Built-in's own.
                return nil
            }
        } + [
            add(
                ShortcutsFilterEntry.addApplication,
                .openApplications,
                ApplicationsGroup.addLabel
            ),
            add(
                ShortcutsFilterEntry.addAppleShortcut,
                .appleShortcuts,
                AppleShortcutsCard.addLabel
            ),
            add(
                ShortcutsFilterEntry.addSequence,
                .keySequences,
                KeySequencesCard.addLabel
            ),
            add(
                ShortcutsFilterEntry.addLua,
                .luaBindings,
                AdvancedLuaGroup.addLabel
            ),
        ]
    }

    private func row(
        _ binding: KeyBinding,
        _ part: ShortcutsPagePart,
        _ names: [String]
    ) -> ShortcutsFilterEntry {
        ShortcutsFilterEntry(
            id: binding.id.uuidString,
            part: part,
            names: names,
            combo: KeyCombo.parse(binding.combo),
            titles: [part.title],
            isBinding: true
        )
    }

    private func add(
        _ id: String,
        _ part: ShortcutsPagePart,
        _ name: String,
        _ titles: [String]? = nil
    ) -> ShortcutsFilterEntry {
        ShortcutsFilterEntry(
            id: id,
            part: part,
            names: [name],
            titles: titles ?? [part.title],
            counts: false
        )
    }
}

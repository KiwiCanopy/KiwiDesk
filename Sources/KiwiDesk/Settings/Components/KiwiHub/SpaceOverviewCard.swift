import KiwiDeskCore
import SwiftUI

/// The Space overview's card on the KiwiHub page (#4528), applied at
/// once: which screens it opens on, then what it shows.
struct SpaceOverviewCard: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let luaOwned = !model.guiManaged
        SettingsSection(
            SettingsCatalog.kiwiHub.spaceOverview,
            caption: SpaceOverviewCardWords.caption,
            liveNote: luaOwned ? nil : LiveSettingNote.text
        ) {
            ForEach(KiwiHubRowOrder.spaceOverview, id: \.id) { row($0) }
            if luaOwned {
                Text(GeneralGateHelp.sentence(for: .luaOwned))
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                CrossReferenceRow(
                    prose: SpaceOverviewCardWords.foot,
                    linkTitle: SpaceOverviewCardWords.footLink,
                    destination: .shortcuts,
                    row: SettingsCatalog.shortcuts.spaceOverviewBinding
                )
            }
        }
    }

    private func isInert(_ key: SettingKey) -> Bool {
        SpaceOverviewGates(guiManaged: model.guiManaged).isInert(key)
    }

    @ViewBuilder private func row(_ key: SettingKey) -> some View {
        switch key {
        case .spaceOverview(.screens):
            screens(isInert(key))
        case .spaceOverview(.showNames):
            ToggleRow(
                label: SettingsCatalog.kiwiHub.spaceOverviewNames.text,
                isOn: Binding(
                    get: { model.appWide.spaceOverviewShowNames },
                    set: { model.setSpaceOverviewNames($0) }
                ),
                help: SpaceOverviewCardWords.namesHelp,
                disabled: isInert(key)
            )
            .searchAnchored(SettingsCatalog.kiwiHub.spaceOverviewNames)
        default:
            let _ = assertionFailure("unrendered census key: \(key.id)")
            EmptyView()
        }
    }

    /// Live with one screen too: the value outlives a docking, as
    /// Wrap around's does.
    private func screens(_ inert: Bool) -> some View {
        DropdownRow(
            label: SettingsCatalog.kiwiHub.spaceOverviewScreens.text,
            spokenValue: SpaceOverviewCardWords.title(
                model.appWide.spaceOverviewScreens
            ),
            help: SpaceOverviewCardWords.screensHelp
        ) {
            Picker(
                "",
                selection: Binding(
                    get: { model.appWide.spaceOverviewScreens },
                    set: { model.setSpaceOverviewScreens($0) }
                )
            ) {
                ForEach(SpaceOverviewScreens.allCases, id: \.self) {
                    Text(SpaceOverviewCardWords.title($0)).tag($0)
                }
            }
            .disabled(inert)
        }
        .searchAnchored(SettingsCatalog.kiwiHub.spaceOverviewScreens)
    }
}

/// Resolves the card's one gate. KiwiHub's Spaces side being off
/// changes nothing here: the overview opens without KiwiHub.
struct SpaceOverviewGates {
    /// Whether `gui.json` owns the config.
    let guiManaged: Bool

    static let resolved: Set<SettingKey> = Set(KiwiHubRowOrder.spaceOverview)

    func isInert(_ key: SettingKey) -> Bool {
        assert(Self.resolved.contains(key), "not this card's: \(key.id)")
        return !guiManaged
    }
}

/// The card's own words.
@MainActor
enum SpaceOverviewCardWords {
    static var caption: String {
        L(
            "space_overview.settings.caption",
            "See your Spaces in full screen, with live pictures of "
                + "their windows. It opens on its own, apart from KiwiHub."
        )
    }

    static var screensHelp: String {
        L(
            "space_overview.settings.screens.help",
            "%1$@: every screen shows its own Spaces, and you can drag a "
                + "window from one screen to another. %2$@: the overview "
                + "opens on that screen alone and shows only its Spaces. "
                + "With one screen, both work the same.",
            title(.all),
            title(.pointer)
        )
    }

    static var namesHelp: String {
        L(
            "space_overview.settings.names.help",
            "Shows each Space's name above it, with the current Space "
                + "highlighted. Without names, the Spaces stand closer "
                + "together."
        )
    }

    static func title(_ screens: SpaceOverviewScreens) -> String {
        switch screens {
        case .all:
            L("space_overview.settings.screens.all", "All screens")
        case .pointer:
            L(
                "space_overview.settings.screens.pointer",
                "Screen with the pointer"
            )
        }
    }

    static var foot: String {
        L(
            "space_overview.settings.shortcut",
            "Set its shortcut in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    static var footLink: String {
        KiwiHubSideWords.shortcutsPath(L("app.name", "KiwiDesk"))
    }
}

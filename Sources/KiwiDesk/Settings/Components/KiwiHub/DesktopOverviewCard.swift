import KiwiDeskCore
import SwiftUI

/// What a Space's row in KiwiHub's Desktop overview shows before the
/// Space's ID (#4460), applied at once.
struct DesktopOverviewCard: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let luaOwned = !model.guiManaged
        SettingsSection(
            SettingsCatalog.kiwiHub.overview,
            caption: L(
                "kiwihub.overview.caption",
                "What each Space's row shows before its name."
            ),
            liveNote: luaOwned ? nil : LiveSettingNote.text
        ) {
            ForEach(KiwiHubRowOrder.overview, id: \.id) { row($0) }
            // One gate over the card, so one line says why.
            if let reason = KiwiHubRowOrder.overview.lazy
                .compactMap(inertReason).first
            {
                Text(DesktopOverviewGateHelp.sentence(for: reason))
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func inertReason(
        _ key: SettingKey
    ) -> DesktopOverviewGates.InertReason? {
        DesktopOverviewGates(
            guiManaged: model.guiManaged,
            isSideOn: model.isKiwiHubSideOn(.desktops)
        ).inertReason(for: key)
    }

    @ViewBuilder private func row(_ key: SettingKey) -> some View {
        switch key {
        case .desktopOverview(.spaceIcons):
            toggle(
                SettingsCatalog.kiwiHub.spaceIcons,
                key: key,
                part: .icon,
                help: L(
                    "kiwihub.overview.space_icons.help",
                    "Shows the icon you gave a Space in front of its "
                        + "name. A Space without an icon shows its name "
                        + "alone."
                )
            )
        case .desktopOverview(.layoutSymbols):
            toggle(
                SettingsCatalog.kiwiHub.layoutSymbols,
                key: key,
                part: .layout,
                help: L(
                    "kiwihub.overview.layout_symbols.help",
                    "Shows the symbol of the layout each Space uses now."
                )
            )
        default:
            let _ = assertionFailure("unrendered census key: \(key.id)")
            EmptyView()
        }
    }

    private func toggle(
        _ control: SettingsControl,
        key: SettingKey,
        part: KiwiHubSpacePart,
        help: String
    ) -> some View {
        ToggleRow(
            label: control.text,
            isOn: Binding(
                get: { model.isSpacePartOn(part) },
                set: { model.setSpacePart(part, on: $0) }
            ),
            help: help,
            disabled: inertReason(key) != nil
        )
        .searchAnchored(control)
    }
}

import KiwiDeskCore
import SwiftUI

/// The KiwiHub page's first card (#4166): its sides, on or off and in
/// order, applied at once. Where `init.lua` owns the config the list
/// greys row by row, since the Clipboard switch stays live (#4167).
struct KiwiHubSidesCard: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let luaOwned = model.kiwiHubSidesReason == .appWideLuaOwned
        SettingsSection(
            SettingsCatalog.kiwiHub.sides,
            caption: KiwiHubSideWords.caption,
            liveNote: luaOwned ? nil : LiveSettingNote.text
        ) {
            KiwiHubSideList(model: model)
            if luaOwned {
                Text(KiwiHubSideWords.luaOwned)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // The shortcuts may be init.lua's too, so this link
                // would send its owner to the wrong page.
                CrossReferenceRow(
                    prose: KiwiHubSideWords.foot,
                    linkTitle: KiwiHubSideWords.footLink,
                    destination: .shortcuts,
                    row: SettingsCatalog.shortcuts.kiwiHubKeys
                )
            }
        }
    }
}

/// "Off in KiwiHub." under a shortcut or gesture whose side is off,
/// linking to the page that turns it on; plain text while that page
/// is hidden (#18).
struct KiwiHubSideOffNote: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        if SettingsDestination.kiwiHub.isReachable(
            editingStoredProfile: model.editingStoredProfile
        ) {
            CrossReferenceRow(
                prose: KiwiHubSideWords.offLink,
                linkTitle: SettingsDestination.kiwiHub.title,
                destination: .kiwiHub,
                row: SettingsCatalog.kiwiHub.sides
            )
        } else {
            Text(
                KiwiHubSideWords.offIn(SettingsDestination.kiwiHub.title)
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

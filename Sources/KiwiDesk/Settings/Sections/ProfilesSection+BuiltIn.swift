import KiwiDeskCore
import SwiftUI

/// The Built-in card: one Starter row standing for every Starter
/// file (#3644 ▸ Profiles page split ruling 2). No second line,
/// no rename, delete or make default; the "loaded" badge, else
/// Load.
extension ProfilesSection {
    @ViewBuilder var builtInSection: some View {
        if let starter = ProfilesFamilyRows.starterRow(
            model.profileSummaries
        ) {
            SettingsSection(SettingsCatalog.profiles.builtIn) {
                starterRow(starter)
            }
        }
    }

    private func starterRow(_ starter: ProfileSummary) -> some View {
        HStack(alignment: .center) {
            // The counters' column, left empty: the Starter adapts
            // to any screens, so it names no count.
            Color.clear
                .frame(width: ProfileCounters.columnWidth, height: 1)
                .accessibilityHidden(true)
            Text(Self.starterName)
                .lineLimit(1)
                .truncationMode(.tail)
            if starter.name == model.activeProfile {
                BadgeChip(
                    label: L("profiles.badge.loaded", "loaded")
                )
            }
            Spacer()
            if starter.name != model.activeProfile {
                ProfileLoadButton(
                    model: model,
                    name: starter.name,
                    shownName: Self.starterName,
                    controlSize: .large
                )
                .focused($returningRow, equals: starter.name)
            }
        }
    }

    /// The Starter's one name on the page and in KiwiHub.
    static var starterName: String {
        L("profiles.starter.name", "Starter")
    }
}

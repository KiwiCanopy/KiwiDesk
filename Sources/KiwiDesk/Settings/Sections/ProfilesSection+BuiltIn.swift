import KiwiDeskCore
import SwiftUI

/// The Built-in card: one Starter row standing for every Starter
/// file (#3644 ▸ Profiles page split ruling 2). No counters, since
/// it adapts to any screens, which its one sub-line says (#3769,
/// #3644's last ruling); no rename, delete or make default; the
/// "loaded" badge, else Load, and Restore (#3754).
extension ProfilesSection {
    @ViewBuilder var builtInSection: some View {
        if let starter = ProfilesFamilyRows.starterRow(
            model.profiles.summaries
        ) {
            SettingsSection(SettingsCatalog.profiles.builtIn) {
                starterRow(starter)
            }
        }
    }

    private func starterRow(_ starter: ProfileSummary) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(Self.starterName)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if starter.name == model.activeProfile {
                        BadgeChip(
                            label: L("profiles.badge.loaded", "loaded")
                        )
                    }
                }
                Text(Self.starterAdapts)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
            restoreButton(starter.name)
        }
    }

    /// Rebuilds the Starter in place, behind its confirm (#3754):
    /// the trash's slot on the rows above, since it rewrites the file.
    private func restoreButton(_ name: String) -> some View {
        Button {
            model.confirmingStarterRestore(name)
        } label: {
            Image(systemName: "arrow.counterclockwise")
        }
        .buttonStyle(.borderless)
        .iconButtonAffordance(
            L(
                "profiles.starter.restore.help",
                "Restore the Starter for the screens connected now"
            )
        )
    }

    /// The row's sub-line: why it carries no counters (#3769).
    static var starterAdapts: String {
        L(
            "profiles.starter.adapts",
            "Adapts to the screens you connect, any number and any size."
        )
    }

    /// The Starter's one name on the page and in KiwiHub.
    static var starterName: String {
        L("profiles.starter.name", "Starter")
    }
}

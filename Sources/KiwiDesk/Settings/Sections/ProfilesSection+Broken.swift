import KiwiDeskCore
import SwiftUI

/// Unreadable profile rows in App ▸ Profiles
/// (`ProfileBrokenText`, #171, #246). Deliberately absent from
/// the census, Reveal included (#678 Phase 4 pass 6): a row that
/// exists only while a file is broken cannot be a search result
/// without stranding whoever picks it on a healthy install — the
/// route in is the config-error badge, present exactly when
/// these rows are.
extension ProfilesSection {
    @ViewBuilder var brokenGroup: some View {
        SettingsGroupHeader(
            L("profiles.broken.title", "Couldn't load")
        )
        .padding(.top, 4)
        ForEach(model.profiles.broken) { broken in
            brokenRow(broken)
        }
    }

    /// Focus neighbor within broken profile list after deletion
    /// (`DeletionFocus`, #816).
    func neighbourBrokenAfter(_ name: String) -> String? {
        DeletionFocus.neighbour(
            after: name,
            in: model.profiles.broken.map(\.name)
        )
    }

    private func brokenRow(_ broken: BrokenProfile) -> some View {
        let name = broken.name
        return HStack(alignment: .firstTextBaseline) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(SettingsTheme.warningInk)
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .foregroundStyle(.secondary)
                Text(ProfileBrokenText.message(for: broken.cause))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                model.onRevealProfile(name)
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .focused($returningRow, equals: name)
            // The Config Issues panel's own key, not a second
            // one: it labels this exact action on this exact file
            // (code review 2026-08-11).
            .iconButtonAffordance(
                L("config_issues.reveal", "Reveal in Finder")
            )
            // Same `reload()` tail as the healthy-row Delete, so
            // the same confirm (#515, #1619).
            Button {
                model.confirmingProfileDelete(name) {
                    let neighbour = neighbourBrokenAfter(name)
                    model.deleteProfile(named: name)
                    returningRow = neighbour
                }
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            // Another Mac's newer profile is never deleted here;
            // the caption says why (#2324 ruling 2).
            .disabled(broken.cause == .newerFormat)
            .iconButtonAffordance(
                L("profiles.delete.help", "Delete profile")
            )
        }
    }
}

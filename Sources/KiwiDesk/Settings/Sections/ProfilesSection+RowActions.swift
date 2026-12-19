import KiwiDeskCore
import SwiftUI

/// Profile row action controls (Load, Delete, #515, #789, #816).
extension ProfilesSection {
    // Load confirms discard when edits are pending (#515), and is
    // the header's own (#1393); Delete always confirms (#1619).
    func loadButton(
        _ summary: ProfileSummary
    ) -> some View {
        ProfileLoadButton(
            model: model,
            name: summary.name,
            controlSize: .large
        )
        // Focus return target on dismissal (#816).
        .focused($returningRow, equals: summary.name)
        .help(
            summary.matchesConnectedCount
                ? ""
                : L(
                    "profiles.other_count.help",
                    "Saved for a different number of screens — "
                        + "loads with unsaved changes."
                )
        )
    }

    func deleteButton(_ name: String) -> some View {
        Button {
            model.confirmingProfileDelete(name) {
                // Determine focus target before mutation (#816).
                let neighbour = neighbourAfterDeleting(name)
                model.deleteProfile(named: name)
                returningRow = neighbour
            }
        } label: {
            Image(systemName: "trash")
        }
        .buttonStyle(.borderless)
        .iconButtonAffordance(
            L("profiles.delete.help", "Delete profile")
        )
    }
}

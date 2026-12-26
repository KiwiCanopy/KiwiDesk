import KiwiDeskCore
import SwiftUI

/// Settings ▸ Spaces' view-only rows (#1790): the Spaces the live
/// profile does not hold, after its own rows and the "+".
extension SpacesSection {
    /// The live Spaces the profile does not hold (#1790), after its
    /// own rows and the "+": temporary, then held. The LIVE page
    /// only — a stored profile's page is another arrangement.
    @ViewBuilder func liveOnlyRows(
        _ columns: SpaceRowColumns
    ) -> some View {
        if !model.editingStoredProfile {
            let temporary = model.liveOnlySpaces.filter(\.isTemporary)
            ForEach(temporary) { liveOnlyRow($0, columns) }
            // Under the rows it explains, outside their grey.
            if !temporary.isEmpty, !temporary.contains(where: \.canAdd) {
                CrossReferenceRow(
                    prose: Self.noProfileProse,
                    linkTitle: SettingsDestination.profiles.title,
                    destination: .profiles
                )
            }
            ForEach(model.liveOnlySpaces.filter { !$0.isTemporary }) {
                liveOnlyRow($0, columns)
            }
        }
    }

    private func liveOnlyRow(
        _ space: LiveOnlySpace,
        _ columns: SpaceRowColumns
    ) -> some View {
        LiveOnlySpaceRow(space: space, columns: columns) {
            model.core.addSpaceToProfile(space.id)
        }
    }
}

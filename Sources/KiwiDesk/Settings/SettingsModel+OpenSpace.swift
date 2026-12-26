import KiwiDeskCore
import SwiftUI

/// Every door to the Space whose settings stand open under its row
/// on the Spaces page (#4152), one at a time.
extension SettingsModel {
    /// Opens or closes the settings under a Space's row.
    func toggleSpaceSettings(_ space: SpaceID, _ reduceMotion: Bool) {
        withAnimation(SettingsDisclosureMotion.open(reduceMotion)) {
            if nav.openSpace == space {
                closeSpaceSettings()
            } else {
                // A field still being typed in lands before the row
                // it stands in closes.
                commitFocusedField()
                nav.openSpace = space
            }
        }
    }

    func closeSpaceSettings() {
        guard nav.openSpace != nil else { return }
        commitFocusedField()
        nav.openSpace = nil
        dropClickedFocus()
    }

    /// After an edit that may have taken the open Space away: left
    /// behind, a later Space of that name would open by itself.
    func settleOpenSpace() {
        guard let open = nav.openSpace, !config.spaces.contains(open)
        else { return }
        nav.openSpace = nil
    }
}

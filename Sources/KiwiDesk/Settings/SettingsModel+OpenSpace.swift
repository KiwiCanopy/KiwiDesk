import KiwiDeskCore
import SwiftUI

/// Every door to the Space whose settings stand open under its row
/// on the Spaces page (#4152), one at a time. A rename carries it
/// along (`renameSpace`).
extension SettingsModel {
    /// Opens or closes the settings under a Space's row. Answers the
    /// Space's name now, which the commit may have changed.
    @discardableResult
    func toggleSpaceSettings(
        _ space: SpaceID,
        _ reduceMotion: Bool
    ) -> SpaceID? {
        withAnimation(SettingsDisclosureMotion.open(reduceMotion)) {
            nav.openSpace == space
                ? closeSpaceSettings() : openSpaceSettings(space)
        }
    }

    /// Opens `space`; nil where the draft does not list it. Marked
    /// open before the focused field commits, so that field's rename
    /// carries the mark.
    @discardableResult
    func openSpaceSettings(_ space: SpaceID) -> SpaceID? {
        nav.openSpace = space
        settleOpenSpace()
        commitFocusedField()
        return nav.openSpace
    }

    @discardableResult
    func closeSpaceSettings() -> SpaceID? {
        guard nav.openSpace != nil else { return nil }
        commitFocusedField()
        let closed = nav.openSpace
        nav.openSpace = nil
        dropClickedFocus()
        return closed
    }

    /// After any change of the draft's Spaces (`config`'s `didSet`):
    /// left behind, a later Space of that name would open by itself.
    func settleOpenSpace() {
        guard let open = nav.openSpace, !config.spaces.contains(open)
        else { return }
        nav.openSpace = nil
    }

    /// Runs a revert, whose click leaves no focus on a Space it closed.
    func revertingUnderOpenSpace(_ revert: () -> Void) {
        let was = nav.openSpace
        revert()
        if was != nil, nav.openSpace == nil { dropClickedFocus() }
    }
}

import Foundation
import KiwiDeskCore

/// A Space rename in the draft (#13), and the pins it carries at
/// Save (#3644): the draft holds one screen count's pins, so the
/// rename is logged for the Save to move the others.
extension SettingsModel {
    /// Renames `from` to `to` in the draft — every door that renames
    /// a Space in Settings takes this, never `config.renameSpace`
    /// beside it. False where the draft refused the name.
    @discardableResult
    func renameSpace(from: SpaceID, to: SpaceID) -> Bool {
        // Read first: the old name's going closes it.
        let isOpen = nav.openSpace == from
        guard config.renameSpace(from: from, to: to) else {
            return false
        }
        draftLog.spaces.log(from: from, to: to)
        if isOpen { nav.openSpace = to }
        return true
    }

    /// The renames a Save carries: each from a Space the baseline
    /// lists to one the draft lists, where the new name is no
    /// untouched stored Space's. The old name may be listed again,
    /// by a rename (a swap) or a Space added under it. Stricter than a
    /// lineup's `carrying`: a deleted Space's name keeps its pins at
    /// the screen counts the draft does not show.
    var spaceRenamesToCarry: [SpaceID: SpaceID] {
        let renamed = draftLog.spaces.names
        let stored = Set(cleanConfig.spaces)
        return spaceRenamesLive.filter {
            !stored.contains($0.value) || renamed[$0.value] != nil
        }
    }

    /// Every rename the Save makes live, one to a deleted Space's name
    /// included: its windows stay in it (#4362).
    var spaceRenamesLive: [SpaceID: SpaceID] {
        draftLog.spaces.pairs(
            stored: Set(cleanConfig.spaces),
            drafted: Set(config.spaces)
        ).names
    }
}

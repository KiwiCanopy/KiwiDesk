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
        var config = config
        guard config.renameSpace(from: from, to: to) else {
            return false
        }
        // Logged first: the write counts the draft's changes, whose
        // reach reads the log (#4441).
        draftLog.spaces.log(from: from, to: to)
        draftLog.entries.log(
            space: from,
            to: to,
            from: self.config,
            to: config
        )
        self.config = config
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

    /// What the renames made of the page's rules, shortcuts and gestures
    /// (#4441); the pairs a Save carries are `spaceRenamesToCarry`.
    var pageRenames: RenameRecord { draftLog.entries }

    /// A shortcut a rename took off the page and that is on it again is
    /// the user's from here on. Every write of the page asks, so the
    /// log is written only where it has one.
    func endReturnedRows() {
        guard draftLog.entries.hasDropped else { return }
        draftLog.entries.prune(to: config)
    }

    /// Whom those renames reach.
    var renameReach: RenameReach {
        guard let layeredReach, let editing = reachProfile else {
            return .none
        }
        return layeredReach.renameReach(pageRenames, editing: editing)
    }
}

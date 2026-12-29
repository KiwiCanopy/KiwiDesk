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
        return draftLog.spaces
            .pairs(stored: stored, drafted: Set(config.spaces)).names
            .filter { !stored.contains($0.value) || renamed[$0.value] != nil }
    }

    /// Every rename the page's rules, shortcuts and gestures went
    /// through (#4441). Wider than `spaceRenamesToCarry`: they name the
    /// new Space though the draft deleted it since, or took the name
    /// from a Space it deleted.
    var pageRenames: PageRenames {
        let spaces = Set(cleanConfig.spaces)
        let lineups = Set(cleanConfig.lineups.map(\.name))
        return PageRenames(
            spaces: draftLog.spaces.names.filter { spaces.contains($0.key) },
            lineups: draftLog.lineups.names.filter {
                lineups.contains($0.key)
            }
        )
    }

    /// Whom those renames reach.
    var renameReach: RenameReach {
        guard let layeredReach, let editing = reachProfile else {
            return .none
        }
        return layeredReach.renameReach(pageRenames, editing: editing)
    }
}

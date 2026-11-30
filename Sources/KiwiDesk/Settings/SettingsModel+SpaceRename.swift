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
        guard config.renameSpace(from: from, to: to) else {
            return false
        }
        var renamed = screenNumbering.renamedSpaces
        let stored = renamed.first { $0.value == from }?.key ?? from
        renamed[stored] = to
        screenNumbering.renamedSpaces = renamed.filter { $0.key != $0.value }
        return true
    }

    /// The renames a Save carries: each from a Space the baseline
    /// lists to one the draft lists, where neither name is still
    /// another Space's — save a name another rename took or gave,
    /// as in a swap.
    var spaceRenamesToCarry: [SpaceID: SpaceID] {
        let renamed = screenNumbering.renamedSpaces
        let stored = Set(cleanConfig.spaces)
        let drafted = Set(config.spaces)
        let taken = Set(renamed.values)
        return renamed.filter { from, to in
            stored.contains(from) && drafted.contains(to)
                && (!drafted.contains(from) || taken.contains(from))
                && (!stored.contains(to) || renamed[to] != nil)
        }
    }
}

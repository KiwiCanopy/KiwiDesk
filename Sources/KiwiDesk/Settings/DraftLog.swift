import KiwiDeskCore

/// What the draft did that its own values cannot say: the renames
/// and area merges since the baseline, which a Save, a diff or a
/// revert replays (#3644, #3821). Reset by `reload`.
struct DraftLog: Equatable {
    /// The Spaces the draft renamed: a Save carries their pins at
    /// the screen counts the draft does not show (#3644). Written by
    /// `SettingsModel.renameSpace` alone.
    var spaces = RenameLog<SpaceID>()
    /// The lineups the draft renamed, kept past a deletion for its
    /// revert. Written by `SettingsModel.renameLineup` alone.
    var lineups = RenameLog<String>()
    /// Every rename the page's rules, shortcuts and gestures may have
    /// gone through (#4441): kept though the Space is the draft's own, or
    /// left since and another took its name, which `spaces` forgets.
    var entries = RenameTrail()
    /// The area merges the draft took, in order; `mergeArea`'s alone.
    var mergedAreas: [ScreenAreaRemap] = []
}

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
    /// What the renames made of the page's rules, shortcuts and gestures
    /// (#4441). It names Spaces of its own: `spaces` moves pins, and is
    /// not put back where a Save half landed.
    var renames = RenameRecord()
    /// The renames a Save stored while the rules, shortcuts and gestures
    /// did not land (#4485), name in their files → name on the page. Their
    /// baseline has the files' names, so it is read through these.
    var landedSpaces: [SpaceID: SpaceID] = [:]
    /// The area merges the draft took, in order; `mergeArea`'s alone.
    var mergedAreas: [ScreenAreaRemap] = []
}

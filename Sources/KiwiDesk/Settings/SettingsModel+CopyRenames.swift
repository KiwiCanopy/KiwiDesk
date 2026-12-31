import KiwiDeskCore

/// Save as new profile… (#4441, #4509): the page's own profile is saved
/// with the names its file keeps, and the new one gets what the page
/// shows.
extension SettingsModel {
    /// Takes the renames off the page, its other edits left on it, and
    /// answers what each entry was and is; nil where nothing was renamed.
    func takeRenamesBack() -> RenamedEntries? {
        let (page, record) = (config, pageRenames)
        guard !record.isEmpty else { return nil }
        let was = record.unrenaming(page)
        suppressDirty = true
        config = was
        draftLog.renames = record.settled
        suppressDirty = false
        return RenamedEntries(page: page, was: was, record: record)
    }

    /// Gives the new profile `name` the page's own values as the Save
    /// left them in `page`'s file (#4509), `tiling` naming the tiling-off
    /// ones it wrote (#4513); false where the write failed.
    func giveOwnValues(
        of page: String,
        to name: String,
        tiling: Set<String> = []
    ) -> Bool {
        do {
            try core.carryOwnValues(from: page, to: name, tiling: tiling)
            return true
        } catch {
            profileWarning = ProfileFailure.savingFailed(
                NewerFormatText.detail(error)
            )
            core.onLog("own values save failed: \(error)")
            return false
        }
    }

    /// Writes `entries` for the new profile `name` over the files as the
    /// Save left them; false where a write failed. The shared entries
    /// stay, so the `gui.json` write after it has nothing to undo.
    func giveRenamed(_ entries: RenamedEntries?, to name: String) -> Bool {
        guard let entries, var files = core.ruleReachSnapshot() else {
            return entries == nil
        }
        files.give(entries, to: name)
        return write(files, keysLeftTo: nil) != .failed
    }
}

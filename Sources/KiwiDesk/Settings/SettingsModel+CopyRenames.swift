import KiwiDeskCore

/// Save as new profile… after a rename (#4441): the new profile has the
/// renamed Space, and the page's own keeps the one it had, so the
/// rename's entries are the new profile's.
extension SettingsModel {
    /// Gives the page's rules, shortcuts and gestures the names its
    /// profile's file keeps.
    func takeRenamesBack() {
        let back = pageRenames.inverted
        guard !back.isEmpty else { return }
        var page = config
        // Listed only to let the names move.
        page.spaces = back.spaces.keys.sorted { $0.raw < $1.raw }
        page.lineups = back.lineups.keys.sorted().compactMap {
            Lineup(name: $0, count: 1, cells: [:])
        }
        page = page.replaying(back)
        // Its per-Space overrides are no rules: the draft's stand.
        page.settings.tiling = config.settings.tiling
        suppressDirty = true
        Self.copyRuleHalf(from: page, into: &config)
        suppressDirty = false
    }

    /// Writes the draft's renames for the new profile `name`, over the
    /// files as the Save left them; false where a write failed.
    func carryRenames(into name: String) -> Bool {
        guard !pageRenames.isEmpty, var files = core.ruleReachSnapshot()
        else { return true }
        files.carryRenames(pageRenames, editing: name, isLoaded: true)
        return write(files, keysLeftTo: nil) != .failed
    }
}

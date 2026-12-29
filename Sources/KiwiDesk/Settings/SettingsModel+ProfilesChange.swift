import KiwiDeskCore

/// A profile verb ran beside an open Settings window (#4360).
extension SettingsModel {
    /// A clean draft re-reads its target. An edited one keeps its
    /// edits and follows a renamed profile by its new name, or its
    /// Save would refuse or write to the old one.
    func adoptProfilesChange(_ change: ProfilesChange) {
        switch change {
        case .renamed(let old, let new): followRename(old, to: new)
        case .claimed: adoptClaimedPins()
        case .listed: break
        }
        guard isDirty else { return reload() }
        rereadRuleReach()
        refreshProfiles()
    }

    private func followRename(_ old: String, to new: String) {
        suppressDirty = true
        defer { suppressDirty = false }
        if target == .storedProfile(old) { target = .storedProfile(new) }
        if reachPage == old { reachPage = new }
        reachEdits = reachEdits.handing(old, to: new)
        if let look = lookReachEdits.removeValue(forKey: old) {
            lookReachEdits[new] = look
        }
    }
}

extension SettingsWindowController {
    func adoptProfilesChange(_ change: ProfilesChange) {
        model.adoptProfilesChange(change)
    }
}

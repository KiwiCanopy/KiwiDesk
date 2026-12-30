import AppKit
import KiwiDeskCore

/// Core's writes an open Settings window adopts, and the config
/// issue panel's actions (#68 §3.7, #246), split from
/// `applicationDidFinishLaunching` (#4018).
extension AppDelegate {
    func wireDashboardAdopters() {
        // The error surface (#68 §3.7): the badge and the
        // standalone panel track the last config load.
        configIssues.model.onReload = { [weak self] in
            self?.core.withUserMotion { self?.core.loadConfig() }
        }
        // Core's delete clears the issue row and badge (#246).
        configIssues.model.onDeleteProfile = { [weak self] name in
            guard let self else { return }
            configIssues.model.deleteProfile(name, in: core)
            // Keep an already-open dashboard's greyed row in sync (#246).
            dashboardIfCreated?.refreshProfiles()
        }
        configIssues.model.onRevealProfile = revealProfile
        core.profiles.onCapturedLive = { [weak self] name, write in
            self?.dashboardIfCreated?.adoptCapturedWrite(write, of: name)
        }
        core.onLiveProfileWritten = { [weak self] edit, persisted in
            self?.dashboardIfCreated?.adoptLiveWrite(
                edit,
                persisted: persisted
            )
        }
        core.onShortcutsDropped = { [weak self] spaces in
            self?.dashboardIfCreated?.adoptShortcutDrop(spaces)
        }
        core.onShortcutsAdded = { [weak self] rows in
            self?.dashboardIfCreated?.adoptShortcutAdd(rows)
        }
        core.onLookLibraryChanged = { [weak self] in
            self?.dashboardIfCreated?.refreshLooks()
        }
        core.settingsLink.isDraftDirty = { [weak self] in
            guard let dashboard = self?.dashboardIfCreated else {
                return false
            }
            // Text still being typed counts, as it does for a quit.
            dashboard.commitFocusedField()
            return dashboard.model.isDirty
        }
        core.settingsLink.onPalettesChanged = { [weak self] in
            self?.dashboardIfCreated?.model.refreshPalettes()
        }
        core.settingsLink.onAutoStartChanged = { [weak self] in
            self?.dashboardIfCreated?.model.refreshAutoStart()
        }
        core.settingsLink.classifyShortcuts = {
            KeybindingImportClassifier.classifyForAdoption(&$0)
        }
        core.settingsLink.onConfigAdopted = { [weak self] dropped in
            self?.dashboardIfCreated?.model.showAdopted(dropped)
        }
        core.settingsLink.onSyncChoiceChanged = { [weak self] in
            self?.dashboardIfCreated?.syncChoiceChanged()
        }
        core.settingsLink.onProfilesChanged = { [weak self] change in
            self?.dashboardIfCreated?.adoptProfilesChange(change)
        }
        core.onRulesKept = { [weak self] in
            self?.dashboardIfCreated?.adoptRuleKeep()
        }
        core.sync.onSyncedIn = { [weak self] change in
            self?.dashboardIfCreated?.adoptSyncedChange(change)
        }
        core.sync.onStatusChange = { [weak self] status in
            self?.dashboardIfCreated?.syncStatusChanged(status)
            self?.statusItem?.syncStatusChanged()
        }
    }
}

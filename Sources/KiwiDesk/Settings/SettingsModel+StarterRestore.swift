import Foundation
import KiwiDeskCore

/// The Built-in card's Restore (#3754): Core rebuilds the Starter
/// in place and loads it; the draft follows the file it wrote.
extension SettingsModel {
    /// Parks the restore of the Starter file `name` behind its
    /// confirm, clean or dirty: it discards edits with no undo, and
    /// staged edits fold into the same dialog (#1619).
    func confirmingStarterRestore(_ name: String) {
        pendingDiscard = PendingDiscard(
            kind: .restoreStarter,
            message: restoreMessage,
            confirmLabel: L(
                "profiles.starter.restore.confirm.button",
                "Restore"
            ),
            perform: { [weak self] in self?.restoreStarter(named: name) }
        )
    }

    private var restoreMessage: String {
        isDirty
            ? L(
                "profiles.starter.restore.confirm.message_dirty",
                "The Starter is rebuilt for the screens connected now "
                    + "and loads on them. Its Spaces, layouts, other "
                    + "settings kept in it and edits to its file go, "
                    + "with how it arranged other screen counts. Gaps, "
                    + "colors and the rest of the look are shared with "
                    + "every profile and are kept. "
                    + "Your own profiles keep their settings, and the "
                    + "edits you haven't saved are discarded. You "
                    + "can't undo this. Other screen counts are set up "
                    + "again when you connect them."
            )
            : L(
                "profiles.starter.restore.confirm.message",
                "The Starter is rebuilt for the screens connected now "
                    + "and loads on them. Its Spaces, layouts, other "
                    + "settings kept in it and edits to its file go, "
                    + "with how it arranged other screen counts. Gaps, "
                    + "colors and the rest of the look are shared with "
                    + "every profile and are kept. "
                    + "Your own profiles keep their settings. You "
                    + "can't undo this. Other screen counts are set up "
                    + "again when you connect them."
            )
    }

    /// Restores through Core's one door and narrates a failure from
    /// its case (core-boundaries.md).
    func restoreStarter(named name: String) {
        profileWarning = nil
        do {
            try core.withUserMotion {
                try core.restoreStarter(named: name)
            }
        } catch is StarterRestoreRefusal {
            profileWarning = L(
                "profiles.starter.restore_refused",
                "Only the Starter can be restored."
            )
        } catch let claim as ProfileClaimFailed {
            // The Starter was rebuilt and loaded (#4089).
            profileWarning = ProfileClaimText.loaded(
                claim,
                in: core.profiles
            )
            core.onLog("Starter restored: \(claim)")
        } catch {
            profileWarning = L(
                "profiles.starter.restore_failed",
                "Restoring the Starter failed: %1$@",
                NewerFormatText.detail(error)
            )
            core.onLog("Starter restore failed: \(error)")
        }
        reload()
    }
}

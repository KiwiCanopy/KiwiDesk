import KiwiDeskCore
import SwiftUI

/// Warning banner displayed when macOS Accessibility permission
/// is missing. Non-dismissible (hiding "nothing works" while true
/// is a grey-don't-hide violation), and the rows below stay
/// EDITABLE — the banner says "paused" rather than greying the
/// dashboard, so a setup prepared before the grant is waiting the
/// moment it lands.
struct PermissionPausedBanner: View {
    /// Opens System Settings, or the setup page where the pane
    /// alone does not say which choice to make (`AppDelegate`,
    /// #3929).
    let onResolve: () -> Void
    var offersPerApp = AccessibilityAccess.offersPerApp

    var body: some View {
        WarningBox(
            text: L(
                "settings.permission_paused",
                "Window management is paused. KiwiDesk needs your "
                    + "permission to control your windows."
            )
        ) {
            Button(label) {
                onResolve()
            }
            .settingsActionButton()
        }
    }

    var label: String {
        offersPerApp
            ? L("settings.permission_paused.steps", "Show Steps…")
            : L("common.open_system_settings", "Open System Settings")
    }
}

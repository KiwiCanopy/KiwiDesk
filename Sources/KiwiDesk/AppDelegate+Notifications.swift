import AppKit
import KiwiDeskCore
@preconcurrency import UserNotifications
import os

/// The bare-binary fallback's line. Interpolate `privacy: .public`,
/// or macOS redacts the value, as it does all of `NSLog` (#2835).
private let notificationLog = Logger(
    subsystem: KiwiLog.subsystem,
    category: "notifications"
)

extension AppDelegate {
    /// Posts a system notification about revoked permission.
    /// `UNUserNotificationCenter` requires a real app bundle, so
    /// bare SwiftPM executables fall back to logging only.
    func notifyPermissionLost(_ access: AccessibilityAccess) {
        guard Bundle.main.bundleIdentifier != nil else {
            notificationLog.log(
                """
                KiwiDesk: full Accessibility access lost, now \
                \(String(describing: access), privacy: .public); \
                window management paused.
                """
            )
            return
        }
        // Resolved on the main actor before the completion
        // handler, which runs on an arbitrary queue and can't
        // call the main-actor-isolated `L()`.
        let title = L(
            "notification.permission_lost.title",
            "KiwiDesk stopped managing windows"
        )
        let body = PermissionLostText.body(
            access,
            offersPerApp: AccessibilityAccess.offersPerApp
        )
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(
            options: [.alert]
        ) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            let request = UNNotificationRequest(
                identifier: "kiwidesk.permission-lost",
                content: content,
                trigger: nil
            )
            center.add(request)
        }
    }
}

/// Why management stopped, in words the current macOS's own pane
/// can be found by.
@MainActor
enum PermissionLostText {
    static func body(
        _ access: AccessibilityAccess,
        offersPerApp: Bool
    ) -> String {
        switch GrantRoute.of(access, offersPerApp: offersPerApp) {
        case .accessibility:
            L(
                "notification.permission_lost.body",
                "Accessibility permission was revoked. "
                    + "Re-enable it in System Settings > "
                    + "Privacy & Security > Accessibility."
            )
        case .override:
            L(
                "notification.permission_lost.removed",
                "Its permission was removed. Open KiwiDesk's menu "
                    + "to allow it again."
            )
        case .someApps:
            L(
                "notification.permission_lost.some_apps",
                "It can now control only some apps. Open KiwiDesk's "
                    + "menu to fix it."
            )
        }
    }
}

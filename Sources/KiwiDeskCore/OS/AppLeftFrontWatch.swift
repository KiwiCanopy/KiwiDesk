import AppKit

/// Calls back each time the app of one bundle id leaves the front:
/// the moment a setting made there can be read again. Ends with its
/// owner's reference.
@MainActor
final class AppLeftFrontWatch {
    private let center: NotificationCenter
    private var observer: NSObjectProtocol?

    /// `left` names the app a notification is about; a test hands
    /// its own, since no `NSRunningApplication` can be made.
    init(
        bundleID: String,
        center: NotificationCenter = NSWorkspace.shared.notificationCenter,
        left: @escaping @Sendable (Notification) -> String? = {
            ($0.userInfo?[NSWorkspace.applicationUserInfoKey]
                as? NSRunningApplication)?.bundleIdentifier
        },
        then act: @escaping @MainActor () -> Void
    ) {
        self.center = center
        observer = center.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification,
            object: nil,
            queue: .main
        ) { note in
            guard left(note)?.lowercased() == bundleID else { return }
            MainActor.assumeIsolated { act() }
        }
    }

    isolated deinit {
        if let observer { center.removeObserver(observer) }
    }
}

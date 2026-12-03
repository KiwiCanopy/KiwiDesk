import AppKit
import KiwiDeskCore

extension SettingsWindowController {
    /// Listens for display and space changes to refresh profile topology
    /// snapshots (#678). The refresh runs on the NEXT main turn: the
    /// page re-render it starts would otherwise hold the Desktop
    /// switch's own turn — ring and bars included — for its length,
    /// and it reads the profile a bound Desktop has loaded by then.
    func observeWorkspaceTopology() {
        let refresh: @Sendable (Notification) -> Void = {
            [weak self] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.refreshProfiles() }
            }
        }
        _ = NotificationCenter.default.addObserver(
            forName: NSApplication
                .didChangeScreenParametersNotification,
            object: nil,
            queue: .main,
            using: refresh
        )
        // A turn later too: `monitor_change` also fires at the head
        // of a profile apply, before its pins have moved.
        model.core.bus.addSink { [weak self] event, _ in
            guard event == .monitorChange else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.model.screensSettled()
                }
            }
        }
        _ = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace
                .activeSpaceDidChangeNotification,
            object: nil,
            queue: .main,
            using: refresh
        )
    }
}

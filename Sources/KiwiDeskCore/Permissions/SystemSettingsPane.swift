import AppKit

public enum SystemSettingsPane {
    /// Opens System Settings at `pane`, plainly if the pane URL is
    /// refused.
    @MainActor public static func open(_ pane: URL) {
        if NSWorkspace.shared.open(pane) { return }
        if let app = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: "com.apple.systempreferences"
        ) {
            NSWorkspace.shared.openApplication(
                at: app,
                configuration: .init()
            )
        }
    }
}

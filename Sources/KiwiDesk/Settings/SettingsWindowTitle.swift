import AppKit
import KiwiDeskCore

/// The Settings window's title (#2059 ruling): the area shown —
/// its page's label — or "Settings" on Simple, never the app
/// name. The title bar hides it; the Window menu, Mission
/// Control, VoiceOver and the App Bar read it.
@MainActor
enum SettingsWindowTitle {
    /// The title for `destination`, nil being Simple. Computed per
    /// read, so it follows the language (localization-call-sites.md).
    static func of(_ destination: SettingsDestination?) -> String {
        destination?.title ?? L("settings.title", "Settings")
    }

    /// Keeps `window.title` on the model's area: written now and
    /// on every write of `destination` or the language, through
    /// `SettingsModel.onWindowTitle`. A search or a detail-panel
    /// selection moves no destination, so it keeps the title.
    static func follow(_ model: SettingsModel, in window: NSWindow) {
        model.onWindowTitle = { [weak window] title in
            window?.title = title
        }
    }
}

import Foundation

/// Whether the layout card's live preview stands open (owner,
/// 2026-12-25, #4152 ▸ lane 7): one value for every layout, in
/// `UserDefaults` and never the config, as a display choice. Absent or
/// of another type reads shut.
enum LayoutPreviewPreference {
    static let key = "layoutPreviewOpen"
    static let firstOpen = false

    static func read(from defaults: UserDefaults) -> Bool {
        defaults.object(forKey: key) as? Bool ?? firstOpen
    }

    static func write(_ open: Bool, to defaults: UserDefaults) {
        defaults.set(open, forKey: key)
    }
}

extension SettingsModel {
    /// Opens or shuts the live preview and remembers it, whoever asked:
    /// a click or a search hit. The one writer of `layoutPreviewOpen`.
    func setLayoutPreviewOpen(_ open: Bool) {
        layoutPreviewOpen = open
        LayoutPreviewPreference.write(open, to: preferences)
    }
}

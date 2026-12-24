import SwiftUI

/// What the Shortcuts page's filter leaves drawn (#4152): the one
/// value every card reads, worked out once per pass from
/// `ShortcutsFilterEntry`. Off, it shows everything.
struct ShortcutsFilter: Equatable {
    /// The text, empty while off.
    var text = ""
    /// The rows drawn, by `ShortcutsFilterEntry.id`.
    var ids: Set<String> = []
    var keys: Set<SettingKey> = []
    var parts: Set<ShortcutsPagePart> = []
    /// Rows drawn, the add rows left out.
    var count = 0
    /// No row matches, whatever an open row keeps drawn.
    var foundNone = false
    /// Matches in the page's other part.
    var elsewhere = 0

    static let off = ShortcutsFilter()

    var isLive: Bool { !text.isEmpty }

    func shows(_ id: String) -> Bool { !isLive || ids.contains(id) }

    func shows(_ key: SettingKey) -> Bool {
        !isLive || keys.contains(key)
    }

    func shows(anyOf keys: [SettingKey]) -> Bool {
        keys.contains(where: shows)
    }

    func shows(_ part: ShortcutsPagePart) -> Bool {
        !isLive || part == .conflictBanner || parts.contains(part)
    }

    /// `keys` with the ones holding no drawn row left out.
    func shown(_ keys: [SettingKey]) -> [SettingKey] {
        keys.filter(shows)
    }
}

private struct ShortcutsFilterKey: EnvironmentKey {
    static let defaultValue = ShortcutsFilter.off
}

extension EnvironmentValues {
    /// The Shortcuts page's live filter; off everywhere else.
    var shortcutsFilter: ShortcutsFilter {
        get { self[ShortcutsFilterKey.self] }
        set { self[ShortcutsFilterKey.self] = newValue }
    }
}

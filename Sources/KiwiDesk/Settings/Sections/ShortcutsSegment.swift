import KiwiDeskCore

/// The two parts the Shortcuts page's segmented control shows one at
/// a time (#3184): what KiwiDesk ships and what the user adds. The
/// selection lives on `SettingsNavigation` (#1127); a search hit
/// picks the part that holds it.
enum ShortcutsSegment: String, CaseIterable, Identifiable, Hashable {
    case builtIn
    case personal

    var id: String { rawValue }

    /// The segment's title. Personal is KiwiHub's word for the
    /// user's own shortcuts (`ShortcutGroup.personalTitle`).
    @MainActor var title: String {
        switch self {
        case .builtIn:
            return L("shortcuts.segment.built_in", "Built-in")
        case .personal:
            return ShortcutGroup.personalTitle
        }
    }
}

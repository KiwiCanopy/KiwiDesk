import SwiftUI

/// Settings window responsive width bands (#678,
/// `SettingsResponsiveOrderTests`).
enum SettingsWidthClass: String, CaseIterable, Sendable {
    case wide
    case medium
    case compact
    case tight

    /// The ruled breakpoints, measured on the PAGE column (#4152 ▸
    /// Ruling 6): each is its old window width less the sidebar's
    /// span, so a page sheds at the width it did beside no sidebar.
    static let panelBreakpoint: CGFloat = 1200 - sidebarSpan
    static let rowBreakpoint: CGFloat = 900 - sidebarSpan
    static let chromeBreakpoint: CGFloat = 820 - sidebarSpan
    /// The window's hard minimum — a second copy of it anywhere is
    /// the drift this enum exists to prevent.
    static let minimum: CGFloat = 720
    /// Minimum content height — one fact with two axes, homed
    /// beside `minimum` so surfaces derive from it rather than
    /// restate it (#859).
    static let minimumHeight: CGFloat = 540

    /// Below this WINDOW width the sidebar becomes its icon rail.
    static let railBreakpoint: CGFloat = 760
    /// What the floating sidebar and the rail take from the window:
    /// the panel and its 8 pt either side.
    static let sidebarSpan: CGFloat = 200 + 2 * sidebarInset
    static let railSpan: CGFloat = 76 + 2 * sidebarInset
    static let sidebarInset: CGFloat = 8

    /// Whether a window this wide draws the rail.
    static func drawsRail(window: CGFloat) -> Bool {
        window < railBreakpoint
    }

    /// The page column a window this wide leaves.
    static func column(window: CGFloat) -> CGFloat {
        window - (drawsRail(window: window) ? railSpan : sidebarSpan)
    }

    /// The band for a page column this wide.
    static func of(column width: CGFloat) -> SettingsWidthClass {
        if width >= panelBreakpoint { return .wide }
        if width >= rowBreakpoint { return .medium }
        if width >= chromeBreakpoint { return .compact }
        return .tight
    }

    /// Whether preview panel docks into its own column beside content.
    var docksPanel: Bool { self == .wide }

    /// Whether labelled row stacks its control beneath the label.
    var stacksRows: Bool { self == .compact || self == .tight }

    /// Whether save pill anchors into persistent footer bar.
    var docksSavePill: Bool { stacksRows }

    /// Whether the narrowest chrome sheds its captions.
    var collapsesChrome: Bool { self == .tight }
}

private struct SettingsWidthClassKey: EnvironmentKey {
    static let defaultValue = SettingsWidthClass.wide
}

extension EnvironmentValues {
    /// Injected width band from root `SettingsView` geometry.
    var settingsWidth: SettingsWidthClass {
        get { self[SettingsWidthClassKey.self] }
        set { self[SettingsWidthClassKey.self] = newValue }
    }
}

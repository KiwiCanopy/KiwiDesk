import CoreGraphics

/// The Settings window's widths (#4152 ▸ Rulings 5 and 6,
/// `SettingsShellWidthTests`): its minimum, where the sidebar becomes
/// its rail, and the page column a window leaves. Nothing sheds by
/// width: a page lays out at whatever column it gets.
enum SettingsShellWidth {
    /// The window's hard minimum, and its height's — one fact with
    /// two axes, read by the shell and the window alike.
    static let minimum: CGFloat = 720
    static let minimumHeight: CGFloat = 480

    /// Below this WINDOW width the sidebar becomes its icon rail:
    /// the sidebar shows once it leaves the column the rail has at
    /// the minimum window, so no width draws less (#4152 ▸ 2b).
    static var railBreakpoint: CGFloat {
        breakpoint(minimum: minimum)
    }
    /// The floating sidebar's and the rail's own widths.
    static let sidebarWidth: CGFloat = 200
    static let railWidth: CGFloat = 76
    /// What the sidebar and the rail take from the window: the
    /// panel and its inset either side.
    static let sidebarSpan: CGFloat = sidebarWidth + 2 * sidebarInset
    static let railSpan: CGFloat = railWidth + 2 * sidebarInset
    static let sidebarInset: CGFloat = 8

    /// The span the page starts past, sidebar or rail.
    static func span(rail: Bool) -> CGFloat {
        rail ? railSpan : sidebarSpan
    }

    /// Whether a window this wide draws the rail.
    static func drawsRail(window: CGFloat) -> Bool {
        window < railBreakpoint
    }

    /// The page column a window this wide draws: the window less the
    /// sidebar's or the rail's span (Simple draws neither), capped at
    /// `SettingsTheme.contentMaxWidth`.
    static func column(window: CGFloat, simple: Bool) -> CGFloat {
        let taken = simple ? 0 : span(rail: drawsRail(window: window))
        return min(window - taken, SettingsTheme.contentMaxWidth)
    }

    /// The narrowest page column Advanced draws, what every fit
    /// check measures at: the minimum window beside the rail.
    static var narrowestColumn: CGFloat {
        minimum - railSpan
    }

    /// The minimum #4152 aims for once its page lanes fit it; a fit
    /// check a row already passes there holds it at `goalColumn` too.
    static let goalMinimum: CGFloat = 600
    static var goalColumn: CGFloat {
        goalMinimum - railSpan
    }

    /// What a card's rows get of a page `page` wide, an always-visible
    /// scroll bar's room taken off whichever style shows.
    @MainActor
    static func cardInterior(page: CGFloat) -> CGFloat {
        min(page - LegacyScrollerGutter.width, SettingsTheme.contentMaxWidth)
            - 2 * SettingsMetrics.paneInset
            - 2 * SettingsMetrics.sectionPlateInset
    }

    static func breakpoint(minimum: CGFloat) -> CGFloat {
        minimum - railSpan + sidebarSpan
    }
}

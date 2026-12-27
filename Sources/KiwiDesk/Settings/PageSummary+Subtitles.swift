import KiwiDeskCore

/// Summary lines derived from plain values, so
/// `PageSummaryTests` can drive them without a model.
extension PageSummary {
    /// Layout Standards' line: the minimum window size every layout
    /// shares, or that layouts differ (#2237).
    static func layoutSubtitle(_ settings: TilingSettings) -> String {
        let sizes = settings.minWindowSizes
        guard let width = sizes.shared(.width),
            let height = sizes.shared(.height)
        else {
            return L(
                "page_summary.layout.subtitle_mixed",
                "Modes: %1$d · min window size per layout",
                LayoutMode.allCases.count
            )
        }
        return L(
            "page_summary.layout.subtitle_size",
            "Modes: %1$d · min window %2$d × %3$d pt",
            LayoutMode.allCases.count,
            Int(width),
            Int(height)
        )
    }

    /// Screens' line: exactly one screen with nothing pinned
    /// invites a second one instead of reading "1 connected · 0";
    /// zero screens keep the counts, which stay true (#2690).
    static func screensSubtitle(
        displayCount: Int,
        pinCount: Int
    ) -> String {
        guard displayCount != 1 || pinCount > 0 else {
            return L(
                "page_summary.monitors.subtitle_single",
                "One screen · connect another to place Spaces"
            )
        }
        return L(
            "page_summary.monitors.subtitle",
            "%1$d connected · %2$d Spaces pinned",
            displayCount,
            pinCount
        )
    }
}

extension PageSummary {
    /// How many of KiwiHub's sides are on (#4166).
    static func kiwiHubSubtitle(_ model: SettingsModel) -> String {
        L(
            "page_summary.kiwihub.subtitle",
            "Sides on: %1$d of %2$d",
            model.core.kiwiHubSides.count,
            model.appWide.kiwiHubSides.ordered.count
        )
    }
}

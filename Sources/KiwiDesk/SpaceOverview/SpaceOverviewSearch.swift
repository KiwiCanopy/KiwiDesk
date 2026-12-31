import KiwiDeskCore

/// What typing finds in the Space overview (#4528): windows by app and
/// title, never a Space's name.
@MainActor
enum SpaceOverviewSearch {
    static func finds(
        _ window: DesktopOverview.Window,
        _ query: String
    ) -> Bool {
        rank(window, query) != nil
    }

    /// The windows `query` finds, a match at a name's start first,
    /// else in the order given.
    static func matches(
        _ windows: [DesktopOverview.Window],
        _ query: String
    ) -> [WindowID] {
        windows.enumerated()
            .compactMap { index, window in
                rank(window, query).map { ($0, index, window.id) }
            }
            .sorted { ($0.0, $0.1) < ($1.0, $1.1) }
            .map(\.2)
    }

    private static func rank(
        _ window: DesktopOverview.Window,
        _ query: String
    ) -> Int? {
        [window.title, window.app]
            .compactMap { JumpSearch.nameMatch(query, in: $0)?.tier }
            .min()
    }
}

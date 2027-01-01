import KiwiDeskCore

/// What VoiceOver hears on the Spaces side (#1229): counts
/// without plurals, a Space behind a full-screen one "last shown", a
/// window in macOS full screen named so (#3486).
extension DesktopsText {
    static func spoken(_ state: DesktopsState) -> String {
        if let lineup = state.selectedLineup {
            return spokenSelection(lineup)
        }
        guard let place = state.place, let line = state.line(place)
        else { return "" }
        if let id = state.window, let window = state.overview.window(id) {
            return spoken(window, picked: state.carried.contains(id))
        }
        return spoken(line, at: place, in: state)
    }

    static func spoken(
        _ window: DesktopOverview.Window,
        picked: Bool
    ) -> String {
        let name = named(window, picked: picked)
        guard window.block == .fullScreen else { return name }
        return L(
            "desktop_overview.ax.full_screen",
            "%1$@, %2$@",
            name,
            L("jump.status.fullscreen", "Full Screen")
        )
    }

    private static func named(
        _ window: DesktopOverview.Window,
        picked: Bool
    ) -> String {
        // An untitled window is its app, spoken once.
        guard !window.title.isEmpty else {
            return picked
                ? pickedUp(window.app)
                : window.app
        }
        return picked
            ? L(
                "desktop_overview.ax.window_picked",
                "%1$@, %2$@, picked up",
                window.app,
                window.title
            )
            : L(
                "desktop_overview.ax.window",
                "%1$@, %2$@",
                window.app,
                window.title
            )
    }

    /// A line, its area named on a split screen (#3572 ruling 2):
    /// "Space 3, shown, Right, Studio Display, windows: 3".
    static func spoken(
        _ line: DesktopOverview.SpaceLine,
        at place: DesktopsPlace,
        in state: DesktopsState
    ) -> String {
        let screen = state.overview.screens[place.screen]
        let name = line.space.map(space) ?? unfiled
        let title = DesktopsSideView.title(screen)
        let column =
            screen.area(of: place.line).flatMap(area).map {
                L("desktop_overview.ax.screen_line", "%1$@, %2$@", $0, title)
            } ?? title
        let count = line.windows.count
        guard line.isShown else {
            return L(
                "desktop_overview.ax.place",
                "%1$@, %2$@, windows: %3$d",
                name,
                column,
                count
            )
        }
        return screen.isBehindFullScreen
            ? L(
                "desktop_overview.ax.place_last_shown",
                "%1$@, last shown, %2$@, windows: %3$d",
                name,
                column,
                count
            )
            : L(
                "desktop_overview.ax.place_shown",
                "%1$@, shown, %2$@, windows: %3$d",
                name,
                column,
                count
            )
    }

    /// `name`, an app's or a window's, as one picked up.
    static func pickedUp(_ name: String) -> String {
        L("desktop_overview.ax.app_picked", "%1$@, picked up", name)
    }
}

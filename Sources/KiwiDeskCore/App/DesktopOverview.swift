import Foundation

/// What KiwiHub's Desktops side shows, read at ONE instant when the
/// side opens (#1229): every screen in its physical order, the
/// KiwiDesk Spaces on the macOS Desktop it shows and their windows
/// (#4229). Facts only; the GUI words them (#96).
public struct DesktopOverview: Sendable, Equatable {
    public let screens: [Screen]
    /// The window the user is in, which "Move window there" moves.
    public let yours: WindowID?

    public init(screens: [Screen], yours: WindowID?) {
        self.screens = screens
        self.yours = yours
    }

    /// One connected screen's column.
    public struct Screen: Sendable, Equatable {
        public let display: DisplayID
        /// The screen's own name, shown even with one screen.
        public let name: String
        /// Its place among screens sharing its name (#3496).
        public let position: ScreenNamePosition?
        /// The screen with the menu bar.
        public let isMain: Bool
        /// The screen KiwiHub opened on.
        public let isHere: Bool
        /// Whether the screen shows a full-screen Space, its live
        /// Spaces waiting on the Desktop behind it (#3486).
        public let isBehindFullScreen: Bool
        public let spaces: [SpaceLine]
        /// On a split screen, its areas' groups of `spaces` in
        /// reading order (#3572); empty on an unsplit one. The
        /// contract readers rely on: the ranges are contiguous, in
        /// order from line 0, and cover every line but the unfiled
        /// one, which stays last in none.
        public let areas: [Area]

        public init(
            display: DisplayID,
            name: String,
            isMain: Bool,
            isHere: Bool,
            isBehindFullScreen: Bool = false,
            spaces: [SpaceLine],
            areas: [Area] = [],
            position: ScreenNamePosition? = nil
        ) {
            self.display = display
            self.name = name
            self.position = position
            self.isMain = isMain
            self.isHere = isHere
            self.isBehindFullScreen = isBehindFullScreen
            self.spaces = spaces
            self.areas = areas
        }
    }

    /// One KiwiDesk Space on a screen.
    public struct SpaceLine: Sendable, Equatable {
        /// Nil for the windows no Space holds yet.
        public let space: SpaceID?
        public let mode: LayoutMode?
        /// Whether its screen shows this Space — behind a
        /// full-screen Space, the one it returns to.
        public let isShown: Bool
        public let marker: Marker?
        public let windows: [Window]
        /// The window this Space last focused.
        public let lastFocused: WindowID?

        public init(
            space: SpaceID?,
            mode: LayoutMode?,
            isShown: Bool,
            marker: Marker?,
            windows: [Window],
            lastFocused: WindowID?
        ) {
            self.space = space
            self.mode = mode
            self.isShown = isShown
            self.marker = marker
            self.windows = windows
            self.lastFocused = lastFocused
        }
    }

    /// The Space marker the Space Bar draws (#1507, #1790).
    public enum Marker: Sendable, Equatable {
        case held
        case temporary
    }

    /// One window's icon on a Space line.
    public struct Window: Sendable, Equatable, Identifiable {
        public let id: WindowID
        public let pid: pid_t
        public let app: String
        public let title: String
        /// Why it cannot be picked up, nil where it can.
        public let block: CarryBlock?

        public init(
            id: WindowID,
            pid: pid_t,
            app: String,
            title: String,
            block: CarryBlock?
        ) {
            self.id = id
            self.pid = pid
            self.app = app
            self.title = title
            self.block = block
        }
    }

    /// Why a window cannot be picked up (#1229 ▸ Carrying).
    public enum CarryBlock: Sendable, Equatable {
        case fullScreen
    }
}

extension DesktopOverview {
    /// Every window on the overview.
    public var windows: [Window] {
        screens.flatMap(\.spaces).flatMap(\.windows)
    }

    public func window(_ id: WindowID) -> Window? {
        windows.first { $0.id == id }
    }
}

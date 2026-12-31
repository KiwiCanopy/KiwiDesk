import Foundation

/// What KiwiHub's Desktops side shows, each reading taken at ONE
/// instant (#1229): every screen in its physical order, the
/// KiwiDesk Spaces on the macOS Desktop it shows and their windows
/// (#4229). Facts only; the GUI words them (#96).
public struct DesktopOverview: Sendable, Equatable {
    public let screens: [Screen]
    /// The window the user is in, which "Move window there" moves.
    public let yours: WindowID?
    /// The lineups for the connected screen count, in definition
    /// order (#4229).
    public let lineups: [Lineup]
    /// The lineup a move into each Space would show (#4472), for the
    /// Spaces one can show.
    public let moveLineups: [SpaceID: String]
    /// What each Space's row shows beside its ID (#4460). The lines
    /// carry every fact; the view leaves out what is off.
    public let spaceParts: Set<KiwiHubSpacePart>

    public init(
        screens: [Screen],
        yours: WindowID?,
        lineups: [Lineup] = [],
        moveLineups: [SpaceID: String] = [:],
        spaceParts: Set<KiwiHubSpacePart> = KiwiHubSpaceParts().shown
    ) {
        self.screens = screens
        self.yours = yours
        self.lineups = lineups
        self.moveLineups = moveLineups
        self.spaceParts = spaceParts
    }

    /// One lineup as the connected screens could show it (#4229).
    public struct Lineup: Sendable, Equatable {
        public let name: String
        /// The lineup the screens show now, as `current_lineup`.
        public let isCurrent: Bool
        /// The Spaces showing it would put on the screens.
        public let spaces: [SpaceID]
        /// Why it cannot show now, nil where it can.
        public let block: LineupBlock?
        /// Whether `new_lineup` made it (#4234).
        public let isTemporary: Bool

        public init(
            name: String,
            isCurrent: Bool = false,
            spaces: [SpaceID],
            block: LineupBlock? = nil,
            isTemporary: Bool = false
        ) {
            self.name = name
            self.isCurrent = isCurrent
            self.spaces = spaces
            self.block = block
            self.isTemporary = isTemporary
        }
    }

    /// Why a lineup cannot show.
    public enum LineupBlock: Sendable, Equatable {
        /// No Space of it is in its own area any more.
        case noSpace
        /// Deleted since the overview read it.
        case gone
        /// For another screen count than is connected now.
        case otherScreenCount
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
        /// The Space's own icon, nil without one (#4460).
        public let icon: SpaceGlyph?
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
            icon: SpaceGlyph? = nil,
            mode: LayoutMode?,
            isShown: Bool,
            marker: Marker?,
            windows: [Window],
            lastFocused: WindowID?
        ) {
            self.space = space
            self.icon = icon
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

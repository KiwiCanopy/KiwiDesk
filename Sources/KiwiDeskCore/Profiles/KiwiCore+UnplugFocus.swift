import Foundation

/// The focus a vanished screen owes (#3644 ▸ ruling 4 of the 6.0.0
/// roadmap questions): read at the first report of a screen-count
/// change, before its fold, and paid once the change settles.
struct UnplugFocus: Equatable {
    var window: WindowID
    /// The area key its Space was in.
    var screen: String
    var at: ContinuousClock.Instant
    var wallAt: Date
}

/// What a display report reads before it folds: each Space's
/// area key and the focused window's.
struct SettlingReading: Equatable {
    var screens: [SpaceID: String] = [:]
    var focus: UnplugFocus?
    /// A #3191 restore follow paid while the change settled, which
    /// outranks the unplug follow. Set by every paid restore follow;
    /// the next settling report writes the reading whole.
    var restoreFollowed = false
}

extension KiwiCore {
    /// Each Space's area key and the focus before a
    /// display report folds — only a report pays for the read.
    func settlingReading(for event: KiwiEvent) -> SettlingReading {
        guard case .displaysChanged = event else { return .init() }
        var reading = SettlingReading()
        for area in state.workspaces.allPlacements {
            for space in state.workspaces.spaces(on: area.id) {
                reading.screens[space] = area.key.description
            }
        }
        if let id = focusedWindowID,
            let space = state.workspaces.space(of: id),
            let screen = reading.screens[space]
        {
            reading.focus = UnplugFocus(
                window: id,
                screen: screen,
                at: .now,
                wallAt: wallClock()
            )
        }
        return reading
    }

    /// The first report of a settling change keeps its reading.
    func noteSettling(_ reading: SettlingReading) {
        state.settling = reading
    }

    /// The focus the settling change still owes: none after a press
    /// or a commanded focus since its first report, read before the
    /// settle's own profile choice.
    func unplugFocusStanding() -> UnplugFocus? {
        guard let owed = state.settling.focus else { return nil }
        guard
            !leftPress(since: owed.wallAt),
            !eventLoop.focusCommanded(since: owed.at)
        else {
            onLog(
                "unplug focus: w\(owed.window.raw) not followed — a "
                    + "press or a commanded focus since the report (#3644)"
            )
            return nil
        }
        return owed
    }

    /// On unplug, focus follows the window: where the focused
    /// window's screen is gone, its Space becomes the active one on
    /// the screen it landed on, through the follow-shaped switch so
    /// the float raise and the slide come along. Stands down for a
    /// window gone (a re-keyed tab or a minimize included), full
    /// screen or sticky — a visitor homed elsewhere is sticky
    /// (#1225) — and a focus already there. A twin's screen reads
    /// as connected while its twin is (#3496), and a same-count swap
    /// owes nothing: its stand-in takes the number. True where it
    /// switched, which laid the screens out.
    @discardableResult
    func payUnplugFocus(_ owed: UnplugFocus?) -> Bool {
        guard let owed, !isConnected(screenKey: owed.screen) else {
            return false
        }
        let id = owed.window
        guard let window = state.windows[id],
            !window.isFullscreen, !window.isSticky,
            let space = state.workspaces.space(of: id),
            state.workspaces.display(of: space) != nil,
            state.workspaces.activeSpace != space
                || focusedWindowID != id
        else { return false }
        onLog("unplug focus: Space \(space.raw) follows w\(id.raw) (#3644)")
        followSwitch(
            to: space,
            focusing: id,
            byUser: false,
            pass: .reissue
        )
        return true
    }
}

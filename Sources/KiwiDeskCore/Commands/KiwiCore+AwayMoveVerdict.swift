import Foundation

/// Why `move_to_desktop` refuses a window: the one verdict its two
/// halves answer through, for a tracked window and an away one
/// (#3171).
enum DesktopMoveRefusal: Equatable {
    case pocketed
    case fullScreen
    /// A follow ends with focus on the window, which a minimized or
    /// hidden one cannot take.
    case followHidden
    /// macOS would take the app's other windows along (#3943).
    case severalWindows
    /// A named Space is a membership write a sticky window refuses.
    case sticky
    /// Its last move's frame has not landed yet.
    case stillLanding

    /// The verb's failure text.
    var message: String {
        switch self {
        case .pocketed: KiwiCore.pocketedMoveRefusal
        case .fullScreen: "a full-screen window cannot change Desktop"
        case .followHidden: "Can't follow a minimized or hidden window."
        case .severalWindows: KiwiCore.singleWindowAppsOnly
        case .sticky: KiwiCore.stickyKeepsSpace
        case .stillLanding: "A window moves again once its last move lands."
        }
    }
}

extension KiwiCore {
    /// The window-state half of the verdict, ahead of the Space
    /// parse.
    func awayMoveVerdict(
        _ away: AwayWindow,
        to target: DesktopTarget,
        follow: Bool
    ) -> DesktopMoveRefusal? {
        if state.isPocketed(away.id) { return .pocketed }
        if isFullScreenHost(away.nativeSpace, in: target.spaces) {
            return .fullScreen
        }
        if follow, !away.isUp { return .followHidden }
        if moveTakesOtherWindows(away.id, pid: away.pid) {
            return .severalWindows
        }
        return nil
    }

    /// The half after the Space parse: a sticky window refuses a
    /// named Space, and any move waits while a crossing lands, since
    /// the landing would undo it.
    func awayLateRefusal(
        _ away: AwayWindow,
        naming space: Bool
    ) -> DesktopMoveRefusal? {
        if space, awayIsSticky(away) { return .sticky }
        if desktopMemory.crossingsInFlight.contains(away.id) {
            return .stillLanding
        }
        return nil
    }
}

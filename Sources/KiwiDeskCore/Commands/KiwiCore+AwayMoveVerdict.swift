import Foundation

/// Why a move on KiwiHub's Desktops side refuses a window, read at
/// the press so the panel names the verb's own reason (#3171). For a
/// window on a hidden Desktop it is the one verdict `move_to_desktop`
/// answers through. Core names it; the GUI narrates it.
public enum OverviewMoveRefusal: Sendable, Equatable {
    case pocketed
    case pocketWindow
    case fullScreen
    /// Full screen, asked for another Space of a shown Desktop.
    case fullScreenKeepsSpace(window: String)
    /// The window named is in that Space now.
    case alreadyIn(window: String)
    /// A follow ends with focus on the window, which a minimized or
    /// hidden one cannot take.
    case followHidden
    /// macOS would take the app's other windows along (#3943).
    case severalWindows
    /// A named Space is a membership write a sticky window refuses;
    /// KiwiHub gives a screen-sticky one the same sentence.
    case sticky
    /// Its last move's frame has not landed yet.
    case stillLanding
    /// macOS numbers no such Desktop.
    case unreachable
    /// This macOS lets KiwiDesk move no window between Desktops
    /// (os-private-apis-desktop-routes.md).
    case noDesktopBridge

    /// The failure text: the verb's own for the window's cases; the
    /// parse answers `.unreachable` and `.noDesktopBridge` itself.
    var message: String {
        switch self {
        case .pocketed: KiwiCore.pocketedMoveRefusal
        case .pocketWindow: KiwiCore.outPocketMoveRefusal
        case .fullScreen: "a full-screen window cannot change Desktop"
        case .fullScreenKeepsSpace(let window):
            WindowActionRefusal.cannotChangeSpaceFullScreen(window: window)
                .logReason
        case .alreadyIn(let window):
            WindowActionRefusal.alreadyIn(window: window).logReason
        case .followHidden: "Can't follow a minimized or hidden window."
        case .severalWindows: KiwiCore.singleWindowAppsOnly
        case .sticky: KiwiCore.stickyKeepsSpace
        case .stillLanding: "A window moves again once its last move lands."
        case .unreachable: "no such Desktop"
        case .noDesktopBridge: KiwiCore.noDesktopRoute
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
    ) -> OverviewMoveRefusal? {
        switch state.pocketPhase(of: away.id) {
        case .pocketed: return .pocketed
        case .out: return .pocketWindow
        case nil: break
        }
        if isFullScreenHost(away.nativeSpace, in: target.spaces) {
            return .fullScreen
        }
        if follow, !away.isUp { return .followHidden }
        if moveTakesOtherWindows(away.id, pid: away.pid) {
            return .severalWindows
        }
        return nil
    }

    /// What the verb `overviewMove` picks would refuse for `window`
    /// onto the Desktop `native` now, into `space` where one is named.
    /// It cues nothing: the caller shows the reason itself.
    public func overviewMoveRefusal(
        _ window: WindowID,
        toDesktop native: SkyLight.SpaceID,
        into space: SpaceID?,
        follow: Bool
    ) -> OverviewMoveRefusal? {
        if state.windows[window] != nil {
            return trackedMoveRefusal(
                window,
                toDesktop: native,
                into: space,
                follow: follow
            )
        }
        guard state.awayWindows[window] != nil else { return nil }
        guard canMoveToDesktops else { return .noDesktopBridge }
        let snapshot = desktopMemory.readDesktops()
        guard let number = snapshot.number(of: native),
            let target = Self.desktopTarget(number: number, in: snapshot)
        else { return .unreachable }
        refreshAwayHosts()
        guard let away = state.awayWindows[window] else { return nil }
        if let refusal = awayMoveVerdict(away, to: target, follow: follow) {
            return refusal
        }
        return awayLateRefusal(away, naming: space != nil)
    }

    /// The half after the Space parse: a sticky window refuses a
    /// named Space, and any move waits while a crossing lands, since
    /// the landing would undo it.
    func awayLateRefusal(
        _ away: AwayWindow,
        naming space: Bool
    ) -> OverviewMoveRefusal? {
        if space, awayIsSticky(away) { return .sticky }
        if desktopMemory.crossingsInFlight.contains(away.id) {
            return .stillLanding
        }
        return nil
    }
}

import Foundation

/// Why a Desktop move refuses a window on a hidden Desktop (#3171):
/// the one verdict `move_to_desktop` answers through and KiwiHub's
/// Desktops side reads at the press, so the panel names the verb's
/// own reason. Core names it; the GUI narrates it.
public enum AwayMoveRefusal: Sendable, Equatable {
    case pocketed
    case pocketWindow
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
    /// macOS numbers no such Desktop.
    case unreachable
    /// This macOS lets KiwiDesk move no window between Desktops
    /// (os-private-apis.md).
    case noDesktopBridge

    /// The failure text: the verb's own for the window's cases; the
    /// parse answers `.unreachable` and `.noDesktopBridge` itself.
    var message: String {
        switch self {
        case .pocketed: KiwiCore.pocketedMoveRefusal
        case .pocketWindow: KiwiCore.outPocketMoveRefusal
        case .fullScreen: "a full-screen window cannot change Desktop"
        case .followHidden: "Can't follow a minimized or hidden window."
        case .severalWindows: KiwiCore.singleWindowAppsOnly
        case .sticky: "a sticky window keeps its Space"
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
    ) -> AwayMoveRefusal? {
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

    /// What `move_to_desktop` naming `window` and a Space would
    /// refuse onto the Desktop `native` now. A tracked window answers
    /// only for its app's other windows; its verb cues the rest.
    public func awayMoveRefusal(
        _ window: WindowID,
        toDesktop native: SkyLight.SpaceID,
        follow: Bool
    ) -> AwayMoveRefusal? {
        if let tracked = state.windows[window] {
            return trackedMoveRefusal(tracked, toDesktop: native)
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
        return awayLateRefusal(away, naming: true)
    }

    /// A tracked window's app-wide refusal, where the overview sends
    /// it through the Desktop move at all (`overviewMove`).
    private func trackedMoveRefusal(
        _ window: ManagedWindow,
        toDesktop native: SkyLight.SpaceID
    ) -> AwayMoveRefusal? {
        let snapshot = desktopMemory.readDesktops()
        guard canMoveToDesktops,
            !Self.isShown(native, in: snapshot),
            !holdsLive(native, in: snapshot),
            state.pocketPhase(of: window.id) == nil,
            !window.isFullscreen,
            moveTakesOtherWindows(window.id, pid: window.pid)
        else { return nil }
        return .severalWindows
    }

    /// The half after the Space parse: a sticky window refuses a
    /// named Space, and any move waits while a crossing lands, since
    /// the landing would undo it.
    func awayLateRefusal(
        _ away: AwayWindow,
        naming space: Bool
    ) -> AwayMoveRefusal? {
        if space, awayIsSticky(away) { return .sticky }
        if desktopMemory.crossingsInFlight.contains(away.id) {
            return .stillLanding
        }
        return nil
    }
}

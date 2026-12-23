import Foundation

/// What a Desktop move owes the window itself (#2888), split from
/// `KiwiCore+DesktopMove.swift` at the §2.1 target.
extension KiwiCore {
    nonisolated static let pocketedMoveRefusal =
        "a pocketed window cannot change Desktop"

    /// The refusal of a window no Desktop move may take, in either
    /// form of the verb, ahead of the Space parse. A pocketed
    /// window is filed nowhere (#2446) and a full-screen one has its
    /// own macOS Space (#670); an out pocket window moves as a
    /// sticky one does (#4233).
    func desktopMoveRefusal(_ window: WindowID) -> CommandResponse? {
        guard let verdict = desktopMoveVerdict(window) else { return nil }
        switch verdict {
        case .fullScreen:
            cueWindowAction(
                .cannotMoveFullScreen(window: windowTitle(window)),
                on: window
            )
        case .severalWindows:
            cueWindowAction(.onlySingleWindowApps, on: window)
        default:
            break
        }
        return .fail(verdict.message)
    }

    /// `desktopMoveRefusal`'s decision for a tracked window, cueing
    /// nothing, so KiwiHub reads it ahead of the verb (#3943).
    func desktopMoveVerdict(_ window: WindowID) -> OverviewMoveRefusal? {
        if state.isPocketed(window) { return .pocketed }
        guard let managed = state.windows[window] else { return nil }
        if managed.isFullscreen { return .fullScreen }
        return moveTakesOtherWindows(window, pid: managed.pid)
            ? .severalWindows : nil
    }

    /// Takes focus for a window a shown Desktop's move filed into
    /// the active Space from where it held none, as `move_to_space`
    /// does: the filing stamped the state focus with no raise, and
    /// the split would fail the next focused verb's #292 preflight.
    /// `leaving` is the anchor read before that filing. Every other
    /// move changes no focus.
    func focusIfFiledIntoActiveSpace(
        _ window: WindowID,
        from: SpaceID?,
        leaving: WindowID?,
        target: DesktopTarget
    ) {
        guard window != leaving, target.isCurrent,
            let destination = state.workspaces.space(of: window),
            destination != from,
            destination == state.workspaces.activeSpace
        else { return }
        focusWindow(
            window,
            refocusRetile: false,
            warp: true,
            leaving: leaving
        )
    }
}

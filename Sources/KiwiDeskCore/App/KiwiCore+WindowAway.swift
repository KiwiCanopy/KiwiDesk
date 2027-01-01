import Foundation

/// A window stays on its macOS Desktop unless a call names another
/// (#4233): the one answer to whether it is on a shown one.
extension KiwiCore {
    /// Whether `id` is on a Desktop no screen shows. The compositor
    /// decides where it answers: a slow app's window is tracked for
    /// a beat after the switch away, and filed for one after the
    /// switch back. Else the ledger does. A hidden app's window is
    /// neither tracked, filed nor recorded, so it reads here.
    func windowIsAway(_ id: WindowID) -> Bool {
        let filed = state.awayWindows[id] != nil
        guard
            filed || state.windows[id] != nil || minimizedRecord(id) != nil
        else { return false }
        return windowIsOnShownDesktop(id).map { !$0 } ?? filed
    }

    /// Whether KiwiHub must leave `id` where it is for its Desktop. A
    /// filed window answers until it is tracked again, there being no
    /// window to move.
    func isOnAnotherDesktop(_ id: WindowID) -> Bool {
        state.windows[id] == nil
            ? state.awayWindows[id] != nil : windowIsAway(id)
    }

    /// Raised once a Desktop switch's windows are read, on every
    /// switch: `desktop_change` says nothing where the arriving Space
    /// is a full-screen one (#888).
    public var onDesktopsRead: @MainActor () -> Void {
        get { jump.onDesktopsRead }
        set { jump.onDesktopsRead = newValue }
    }

    /// Raised at the end of every layout pass, held or run: a resize,
    /// a float or a Maximize raises no event of its own (#4528).
    public var onRetile: @MainActor () -> Void {
        get { jump.onRetile }
        set { jump.onRetile = newValue }
    }

    /// Raised at every window title change, many times a second in a
    /// terminal, so its reader gathers them (#4528).
    public var onTitleChange: @MainActor () -> Void {
        get { jump.onTitleChange }
        set { jump.onTitleChange = newValue }
    }

    /// Raised when a window reports a new size, which can be long
    /// after the retile that asked for it, and many times in a drag
    /// (#4576).
    public var onWindowResize: @MainActor () -> Void {
        get { jump.onWindowResize }
        set { jump.onWindowResize = newValue }
    }

    /// Why Move here leaves `id` where it is, whatever its kind of
    /// row: its Desktop, or its own full-screen Space (#2930). A
    /// filed window answers until it is tracked again, there being
    /// no window to move. Asked ahead of every other gate.
    func awayMoveBlock(_ id: WindowID) -> JumpMoveBlock? {
        if let away = state.awayWindows[id] {
            return awayMoveBlock(away, in: desktopMemory.readDesktops())
        }
        guard windowIsAway(id), state.windows[id]?.isFullscreen != true
        else { return nil }
        return .otherDesktop(desktopNumber(hosting: id))
    }

    func awayMoveBlock(
        _ away: AwayWindow,
        in desktops: DesktopSnapshot
    ) -> JumpMoveBlock {
        awayIsFullScreen(away, in: desktops)
            ? .fullScreen
            : .otherDesktop(desktops.number(of: away.nativeSpace))
    }

    /// The Mission Control number of the Desktop hosting `id`.
    func desktopNumber(hosting id: WindowID) -> Int? {
        guard case .hosted(let host) = desktopMemory.readWindowSpace(id)
        else { return nil }
        return desktopMemory.readDesktops().number(of: host)
    }

    /// The app's filed windows, one closed since left out: the
    /// ledger drops it only at its next look.
    func openAwayWindows(app: String) -> [AwayWindow] {
        awayWindows(app: app).filter {
            desktopMemory.readWindowSpace($0.id) != .gone
        }
    }

    /// The app's open windows on a Desktop no screen shows, a
    /// full-screen one left out.
    func windowsElsewhere(bundleID: String) -> [WindowID] {
        let desktops = desktopMemory.readDesktops()
        let filed = openAwayWindows(app: bundleID).filter {
            !awayIsFullScreen($0, in: desktops)
        }
        let tracked = state.windows.all.filter {
            $0.appBundleID?.lowercased() == bundleID && !$0.isFullscreen
                && !$0.isTransientOverlay && windowIsAway($0.id)
        }
        return filed.map(\.id) + tracked.map(\.id)
    }

    /// A refusal a key press would otherwise meet in silence, drawn
    /// on the focused window: the one being looked at.
    func cueOnFocusedWindow(_ refusal: WindowActionRefusal, verb: String) {
        guard let focused = state.workspaces.lastFocused else {
            onLog("\(verb): \(refusal.logReason)")
            return
        }
        cueWindowAction(refusal, on: focused)
    }
}

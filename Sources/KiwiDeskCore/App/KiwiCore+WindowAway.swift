import Foundation

/// A window stays on its macOS Desktop unless a call names another
/// (#4233): the one answer to whether it is on a shown one.
extension KiwiCore {
    /// Whether `id` is on a Desktop no screen shows. The compositor
    /// decides where it answers: a slow app's window is tracked for
    /// a beat after the switch away, and filed for one after the
    /// switch back. Else the ledger does. A hidden app's window is
    /// neither tracked nor filed, so it reads here.
    func windowIsAway(_ id: WindowID) -> Bool {
        let filed = state.awayWindows[id] != nil
        guard filed || state.windows[id] != nil else { return false }
        return windowIsOnShownDesktop(id).map { !$0 } ?? filed
    }

    /// Whether KiwiHub must leave `id` where it is for its Desktop. A
    /// filed window answers until it is tracked again, there being no
    /// window to move.
    public func isOnAnotherDesktop(_ id: WindowID) -> Bool {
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
}

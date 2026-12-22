import Foundation

/// The pocket is per Desktop (#4233): a pocket window stays on its
/// macOS Desktop, and the pocket keys work the windows on the shown
/// ones.
extension KiwiCore {
    /// Whether the pocket window `id` is on a Desktop no screen
    /// shows. The compositor decides where it answers: a slow app's
    /// window is tracked for a beat after the switch away, and filed
    /// for one after the switch back. Else the ledger does. A hidden
    /// app's window is neither tracked nor filed, so it reads here.
    func pocketIsAway(_ id: WindowID) -> Bool {
        let filed = state.awayWindows[id] != nil
        guard filed || state.windows[id] != nil else { return false }
        return windowIsOnShownDesktop(id).map { !$0 } ?? filed
    }

    /// The pocket windows the keys skip.
    func awayPocketWindows() -> Set<WindowID> {
        Set(state.pocket.map(\.window).filter(pocketIsAway))
    }

    /// The general list as the `pocket` key works it. A hidden app's
    /// slot stays in it.
    var shownGeneralPocket: [PocketSlot] {
        state.generalPocket.filter { !pocketIsAway($0.window) }
    }
}

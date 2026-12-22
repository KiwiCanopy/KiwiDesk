import Foundation

/// The pocket is per Desktop (#4233): a pocket window stays on its
/// macOS Desktop, and the pocket keys work the windows on the shown
/// ones.
extension KiwiCore {
    /// Whether the pocket window `id` is on a Desktop no screen
    /// shows. The compositor is asked as well as the ledger: a slow
    /// app's window stays tracked for a beat after the switch. An
    /// unanswered read is no.
    func pocketIsAway(_ id: WindowID) -> Bool {
        if state.awayWindows[id] != nil { return true }
        return state.windows[id] != nil
            && windowIsOnShownDesktop(id) == false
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

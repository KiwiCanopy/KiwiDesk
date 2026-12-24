import Foundation

/// The pocket is per Desktop (#4233): a pocket window stays on its
/// macOS Desktop, and the pocket keys work the windows on the shown
/// ones.
extension KiwiCore {
    /// The pocket windows the keys skip.
    func awayPocketWindows() -> Set<WindowID> {
        Set(state.pocket.map(\.window).filter(windowIsAway))
    }

    /// The general list as the `pocket` key works it. A hidden app's
    /// slot stays in it.
    var shownGeneralPocket: [PocketSlot] {
        state.generalPocket.filter { !windowIsAway($0.window) }
    }
}

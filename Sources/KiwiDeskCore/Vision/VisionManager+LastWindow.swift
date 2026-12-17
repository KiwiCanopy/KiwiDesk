import Foundation

/// The windows focused last, for the one KiwiVision keeps clear
/// behind a pocket window (`KiwiCore+VisionPocket`).
extension VisionManager {
    /// How many are kept: each window marked as a pocket window
    /// while focused uncovers the one before it.
    static let lastWindowLimit = 16

    /// Files `id` as the newest.
    func fileLastWindow(_ id: WindowID) {
        guard lastWindows.first != id else { return }
        lastWindows.removeAll { $0 == id }
        lastWindows.insert(id, at: 0)
        if lastWindows.count > Self.lastWindowLimit {
            lastWindows.removeLast()
        }
    }

    /// Follows a native-tab re-key (#308).
    func rekeyLastWindow(_ old: WindowID, to new: WindowID) {
        lastWindows = lastWindows.filter { $0 != new }
            .map { $0 == old ? new : $0 }
    }
}

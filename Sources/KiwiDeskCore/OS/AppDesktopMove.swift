import Foundation

/// Moves an app to another Desktop where macOS refuses the Desktop
/// bridge (#3943). macOS takes every window the app has, so a caller
/// asks `KiwiCore.appHasOtherWindows` first.
@MainActor
final class AppDesktopMove {
    /// Only from 27.3, where it was measured (2026-12-16, 26C62).
    var isAvailable: () -> Bool = {
        guard #available(macOS 27.3, *) else { return false }
        return SkyLight.assignsProcesses
    }
    var assign: (pid_t, SkyLight.SpaceID) -> Bool = {
        SkyLight.assignProcess($0, to: $1)
    }
    /// The app's windows AX lists with a title-bar button: shown
    /// Desktops only, minimized and hidden ones included.
    var listed: (pid_t) -> [WindowID] = { pid in
        AXHelper.windows(pid: pid).compactMap {
            AXHelper.windowTraits($0, id: nil)
        }
        .filter { $0.hasTitlebarButton == true }.map(\.id)
    }
    /// When a moved window has left its old Desktop's AX list: macOS
    /// lands it within half a second (2026-12-16, 26C62).
    static let settle: Duration = .milliseconds(1000)
    /// Wired in `KiwiCore+Bootstrap`.
    var onLog: @MainActor (String) -> Void = CoreLog.write

    /// Sends `pid`'s windows to `space`, then ends the assignment:
    /// the windows stay, and a window the app opens later does not
    /// follow them there.
    func move(_ pid: pid_t, to space: SkyLight.SpaceID) -> Bool {
        guard isAvailable(), assign(pid, space) else { return false }
        if !assign(pid, 0) {
            onLog("macOS kept pid \(pid) assigned to its new Desktop")
        }
        return true
    }
}

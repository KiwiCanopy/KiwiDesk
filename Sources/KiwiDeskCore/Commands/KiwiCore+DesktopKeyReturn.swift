import ApplicationServices
import Foundation

/// The window an app's desktop took the key from.
struct DesktopKeyTaken: Equatable {
    let pid: pid_t
    let window: WindowID
}

/// Finder remembers the desktop as its key window, so after an empty
/// Space ⌘Tab to Finder would end on the desktop and not on the window
/// the user had there (#3848, measured on macOS 27.2).
extension KiwiCore {
    /// Another app came forward, so the desktop's app is in the
    /// background and its window gets the key back unseen.
    func returnDesktopKey(leftFor pid: pid_t) {
        guard let taken = desktopYield.taken, taken.pid != pid else {
            return
        }
        desktopYield.taken = nil
        desktopYield.giveBack?(taken)
    }

    /// The live give-back. It stands down where the app's key moved to
    /// a window meanwhile, and leaves the debt to a newer hand-over.
    func giveDesktopKeyBack(_ taken: DesktopKeyTaken) {
        guard let element = eventLoop.element(for: taken.window) else {
            return
        }
        let handed = desktopYield.handed
        nonisolated(unsafe) let element = element
        Task { @MainActor [weak self] in
            // Off the main actor: a slow Finder must not hold it.
            let owed = await Task.detached(priority: .userInitiated) {
                AXHelper.desktopKey(pid: taken.pid) == .desktop
                    && !AXHelper.isMinimized(element)
            }.value
            guard let self, owed else { return }
            guard desktopYield.handed == handed else {
                desktopYield.taken = desktopYield.taken ?? taken
                return
            }
            onLog("focus: w\(taken.window.raw) is its app's key again")
            await Task.detached(priority: .userInitiated) {
                AXHelper.makeMain(element)
            }.value
        }
    }
}

import ApplicationServices
import Foundation

/// The window an app's desktop took the key from.
struct DesktopKeyTaken: Equatable {
    let pid: pid_t
    let window: WindowID
}

/// The machine half of giving it back. Both calls wait for the app
/// off the main actor, so a hung Finder blocks nothing.
struct DesktopKeyReturn {
    var key: @MainActor (pid_t) async -> DesktopKeyHandOver.Key
    /// Does nothing for a window gone or minimized.
    var makeMain: @MainActor (WindowID) async -> Void
}

/// Finder remembers the desktop as its key window, so after an empty
/// Space ⌘Tab to Finder would end on the desktop and not on the window
/// the user had there (#3848, measured on macOS 27.2).
extension KiwiCore {
    /// Another app came forward, so the desktop's app is in the
    /// background and its window gets the key back unseen. It stands
    /// down where the app's key moved to a window meanwhile, and keeps
    /// the debt where the desktop is the user's again: its app in front
    /// behind a late landing of an older raise, or a newer hand-over.
    func returnDesktopKey(leftFor pid: pid_t) {
        guard let taken = desktopYield.taken, taken.pid != pid else {
            return
        }
        desktopYield.taken = nil
        guard let machine = desktopYield.giveBack else { return }
        let handed = desktopYield.handed
        desktopYield.returning = Task { @MainActor [weak self] in
            let key = await machine.key(taken.pid)
            guard let self, key == .desktop else { return }
            guard desktopYield.handed == handed,
                frontmostPIDProvider?() != taken.pid
            else {
                desktopYield.taken = desktopYield.taken ?? taken
                return
            }
            onLog("focus: w\(taken.window.raw) is its app's key again")
            await machine.makeMain(taken.window)
        }
    }

    /// The live machine, wired at `start()`.
    func desktopKeyReturn() -> DesktopKeyReturn {
        .init(
            key: { pid in
                await Task.detached(priority: .userInitiated) {
                    AXHelper.desktopKey(pid: pid)
                }.value
            },
            makeMain: { [weak self] window in
                guard let found = self?.eventLoop.element(for: window)
                else { return }
                nonisolated(unsafe) let element = found
                await Task.detached(priority: .userInitiated) {
                    guard !AXHelper.isMinimized(element) else { return }
                    AXHelper.makeMain(element)
                }.value
            }
        )
    }
}

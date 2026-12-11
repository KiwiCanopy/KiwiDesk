import ApplicationServices
import Foundation

/// When Finder's window gets back the key the desktop took (#3848).
extension KiwiCore {
    /// Another app came forward, so the desktop's app is in the
    /// background. A window no longer tracked, closed or on another
    /// Desktop, is owed nothing.
    func returnDesktopKey(leftFor pid: pid_t) {
        guard let machine = desktopYield.giveBack,
            let owed = desktopYield.handOver.owed,
            !owns(front: pid, pid: owed.app)
        else { return }
        guard state.windows[owed.window] != nil else {
            desktopYield.handOver.owed = nil
            return
        }
        desktopYield.handOver.giveBack(machine) { [weak self] in
            self?.onLog($0)
        }
    }

    /// A window of the desktop's app takes the key, by the user's pick
    /// or a raise of ours, so an older one is owed nothing.
    func noteDesktopKeyPicked(_ id: WindowID) {
        guard let owed = desktopYield.handOver.owed,
            state.windows[id]?.pid == owed.app
        else { return }
        desktopYield.handOver.owed = nil
    }

    /// The live machine, wired at `start()`. Its calls wait for the app
    /// off the main actor, so a hung Finder blocks nothing.
    func desktopKeyReturn() -> DesktopKeyHandOver.Return {
        .init(
            key: { pid in
                await Task.detached(priority: .userInitiated) {
                    AXHelper.desktopKey(pid: pid)
                }.value
            },
            front: { [weak self] in self?.frontmostPIDProvider?() },
            makeMain: { [weak self] window in
                guard let found = self?.eventLoop.element(for: window)
                else { return false }
                nonisolated(unsafe) let element = found
                return await Task.detached(priority: .userInitiated) {
                    AXHelper.makeMainUnlessMinimized(element)
                }.value
            }
        )
    }
}

import Foundation

/// What the user set on a window, kept by its id while it is away
/// (#3846): a Desktop switch, a hide and a minimize fold as
/// destroys, and the title may change meanwhile. Only a window's
/// end files it into the app-and-title reopen memory (#160, #414).
extension StateCoordinator {
    /// One window's record. It stays after the return with nothing
    /// parked, so the title memory of a closed namesake never
    /// reaches a window that came back under its own id.
    struct KeptIntent: Sendable, Equatable {
        let pid: pid_t
        var parked: Parked?

        struct Parked: Sendable, Equatable {
            /// The reopen identity the window left with; nil files
            /// nothing at its end: an empty title (#160), or a
            /// pocket window, whose flags are the slot's (#2446).
            var identity: WindowIdentity?
            var floating = false
            var sticky = StickyScope.none
            var reach: Bool?
        }
    }

    /// Parks `window`'s intents as it leaves, whatever the reason;
    /// the gone verdict is not known yet.
    mutating func parkIntent(of window: ManagedWindow) {
        let id = window.id
        var parked = KeptIntent.Parked(
            reach: stickyReachOverrides.removeValue(forKey: id)
        )
        if pocketPhase(of: id) == nil {
            parked.floating = userFloated.remove(id) != nil
            parked.sticky = window.stickyScope
            if WindowIdentity.exists(for: window) {
                parked.identity = WindowIdentity(of: window)
            }
        }
        keptIntents[id] = KeptIntent(pid: window.pid, parked: parked)
    }

    /// Gives an arrival its intents: its own record where it is a
    /// return, else the reopen memory. `wasAway` is a window the
    /// away ledger held, a return though a boot seeded it unseen. A
    /// record of another process is a reused id's, and is dropped.
    mutating func restoreIntents(of window: ManagedWindow, wasAway: Bool) {
        let id = window.id
        let record = keptIntents.removeValue(forKey: id)
        let own = record?.pid == window.pid ? record : nil
        let pocketed = pocketPhase(of: id) != nil
        guard own != nil || wasAway else {
            if !pocketed { restoreReopenMemory(of: window) }
            return
        }
        keptIntents[id] = KeptIntent(pid: window.pid)
        guard let parked = own?.parked else { return }
        if let reach = parked.reach { stickyReachOverrides[id] = reach }
        guard !pocketed else { return }
        if parked.floating { refloat(id) }
        if parked.sticky != .none { windows.setSticky(id, parked.sticky) }
    }

    /// A title that landed late may be a reopened window's (#160);
    /// one that returned under its own id takes nothing from it.
    mutating func restoreReopenMemory(of window: ManagedWindow) {
        guard keptIntents[window.id]?.pid != window.pid else { return }
        restoreFloatOverride(of: window)
        restoreStickyIntent(of: window)
    }

    /// Whether the away window `id` of process `pid` left with a
    /// sticky scope its arrival puts back.
    func keepsSticky(_ id: WindowID, pid: pid_t) -> Bool {
        guard let record = keptIntents[id], record.pid == pid,
            let parked = record.parked
        else { return false }
        return parked.sticky != .none
    }

    /// `id` ended for good: its record passes to the reopen memory,
    /// the last one to end winning a shared identity.
    mutating func fileIntent(of id: WindowID) {
        guard let parked = keptIntents.removeValue(forKey: id)?.parked,
            let identity = parked.identity
        else { return }
        if parked.floating { rememberedFloating.insert(identity) }
        rememberedSticky[identity] =
            parked.sticky == .none ? nil : parked.sticky
    }

    /// Ends every record of an exited app, in id order.
    mutating func fileIntents(pid: pid_t) {
        let ended = keptIntents.filter { $0.value.pid == pid }.keys
        for id in ended.sorted(by: { $0.raw < $1.raw }) {
            fileIntent(of: id)
        }
    }
}

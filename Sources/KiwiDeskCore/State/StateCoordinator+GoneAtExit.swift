import Foundation

/// The windows an app's exit ends for good that no list of its live
/// windows names (#1146, #3988, #4046).
extension StateCoordinator {
    /// The app that owned a window when it left, kept because
    /// neither can be read for sure once the app is gone.
    struct DepartedOwner: Sendable, Equatable {
        /// Why it left: a `vanished` one is named here only where
        /// the away ledger holds no entry for it, and a `restored`
        /// one left before KiwiDesk restarted, for whatever reason
        /// (#4042).
        enum Kind: Sendable { case hidden, vanished, restored, minimized }

        let pid: pid_t
        let app: String
        let bundleID: String?
        let kind: Kind
        /// The Desktop a hidden or minimized window left (#4236);
        /// the away ledger
        /// has a vanished one's.
        var desktop: SkyLight.SpaceID?

        static func hidden(_ window: ManagedWindow) -> Self {
            Self(
                pid: window.pid,
                app: window.appName,
                bundleID: window.appBundleID,
                kind: .hidden
            )
        }
    }

    /// A departed window an exit ends, with what its closing
    /// `window_destroyed` reports. `space` is nil for a minimized or
    /// pocketed window, which is in none.
    struct DepartedWindow: Sendable, Equatable {
        let id: WindowID
        let app: String
        let bundleID: String?
        let space: SpaceID?
        /// The Desktop it left, where one is known.
        var desktop: SkyLight.SpaceID?
        /// The Space it was minimized from (#4236).
        var minimizedFrom: SpaceID?
        /// The row it was put in the pocket from (#4236).
        var pocketedFrom: RowPlace?
    }

    /// The departed windows `pid`'s exit ends: away, hidden,
    /// restored and minimized ones, each once, by id. Read before the
    /// fold.
    func goneAtExit(of pid: pid_t) -> [DepartedWindow] {
        var gone: [WindowID: DepartedWindow] = [:]
        func add(
            _ id: WindowID,
            _ app: String,
            _ bundleID: String?,
            in space: SpaceID?
        ) {
            gone[id] = DepartedWindow(
                id: id,
                app: app,
                bundleID: bundleID,
                space: space
            )
        }
        for record in minimizeOrder where record.pid == pid {
            add(record.id, record.app, record.bundleID, in: nil)
        }
        // A pocketed window can still remember a Space it left before.
        for (id, owner) in departedOwners where owner.pid == pid {
            let left = minimizedFrom(id)
            let space =
                isPocketed(id) || left != nil ? nil : rememberedSpace(of: id)
            add(id, owner.app, owner.bundleID, in: space)
            gone[id]?.minimizedFrom = left
            gone[id]?.desktop = owner.desktop
        }
        for entry in awayWindows.values where entry.pid == pid {
            let space = rememberedSpace(of: entry.id)
            add(entry.id, entry.appName, entry.appBundleID, in: space)
            gone[entry.id]?.desktop = entry.nativeSpace
        }
        for slot in pocket {
            gone[slot.window]?.pocketedFrom = slot.place
        }
        return gone.values.sorted { $0.id.raw < $1.id.raw }
    }

    /// Whether a window the fold just removed left for a while: from
    /// its Space, or from the pocket, where it was in none.
    func departedToReturn(_ id: WindowID) -> Bool {
        if case .departed? = rememberedSpaces[id] { return true }
        return pocketPhase(of: id) != nil
    }
}

import Foundation

/// Minimized window tracking and restore ordering in `StateCoordinator`
/// (#40, #673).
extension StateCoordinator {
    /// Record for a minimized window (`WindowManager.rekey`, #308).
    struct MinimizedWindow: Sendable {
        var id: WindowID
        let pid: pid_t
        let bundleID: String?
        /// What Jump to window lists it by (#1875).
        let app: String
        let title: String
        /// `ManagedWindow.isExtraWindow` as it left (#4525).
        let isExtra: Bool
    }

    /// Records window minimization, newest last. Call while the
    /// window snapshot is still live — the destroy fold erases it
    /// a few lines later. The `removeAll` is not redundant with
    /// the create fold's prune: `WindowManager.rekey` also makes
    /// an id non-nil without passing through that fold
    /// (`EventLoop+AppObservation`).
    mutating func rememberMinimized(_ id: WindowID) {
        guard let window = windows[id] else { return }
        minimizeOrder.removeAll { $0.id == id }
        minimizeOrder.append(
            MinimizedWindow(
                id: id,
                pid: window.pid,
                bundleID: window.appBundleID?.lowercased(),
                app: window.appName,
                title: window.title,
                isExtra: window.isExtraWindow
            )
        )
    }

    /// Removes window from minimize tracking, returning true if found (#40).
    @discardableResult
    mutating func forgetMinimized(_ id: WindowID) -> Bool {
        let before = minimizeOrder.count
        minimizeOrder.removeAll { $0.id == id }
        return minimizeOrder.count != before
    }

    /// Files the place `id` leaves for the Dock (#4236), as a hide's
    /// departure is, and answers the member that takes its Track
    /// column; a window in no Space leaves no place.
    mutating func rememberMinimizedPlace(of id: WindowID) -> WindowID? {
        guard let window = windows[id],
            let space = workspaces.space(of: id)
        else { return nil }
        rememberedSpaces[id] = .minimized(space)
        rememberDepartedSlot(of: id, in: space)
        departedOwners[id] = DepartedOwner(
            pid: window.pid,
            app: window.appName,
            bundleID: window.appBundleID,
            kind: .minimized
        )
        return departedSlots[id]?.handedTo
    }

    /// The Space whose row `id` was minimized from, while it is in
    /// the Dock.
    func minimizedFrom(_ id: WindowID) -> SpaceID? {
        guard case .minimized(let space)? = rememberedSpaces[id]
        else { return nil }
        return space
    }

    /// The windows minimized from `space`, in row order, for the
    /// in-place capture. One that held no share has no place worth
    /// carrying.
    func minimizedWindows(in space: SpaceID) -> [WindowID] {
        rememberedSpaces.keys.filter {
            windows[$0] == nil && minimizedFrom($0) == space
                && !unjudgedFilings.contains($0)
                && departedSlots[$0]?.shareless != true
        }.sorted(by: slotOrder)
    }

    /// Files a replayed Space's minimized windows back, behind every
    /// slot it ranks.
    mutating func adoptMinimized(_ ids: [WindowID], in space: SpaceID) {
        let first = nextSlotRank(in: space)
        for (offset, id) in ids.enumerated()
        where windows[id] == nil && rememberedSpaces[id] == nil {
            retireDepartureRecord(of: id)
            rememberedSpaces[id] = .minimized(space)
            departedSlots[id] = DepartedSlot(rank: first + offset)
        }
    }

    /// A dropped Space takes the places its minimized windows left;
    /// they come back as new windows.
    mutating func forgetMinimizedPlaces(in space: SpaceID) {
        for id in rememberedSpaces.keys
        where minimizedFrom(id) == space {
            rememberedSpaces[id] = nil
            departedOwners[id] = nil
            retireDepartureRecord(of: id)
        }
    }

    /// Clears all minimize records for a terminated process.
    mutating func forgetMinimized(pid: pid_t) {
        minimizeOrder.removeAll { $0.pid == pid }
    }

    /// Returns most recently minimized window ID for bundle ID.
    /// Advisory: the caller must verify the id is still among the
    /// app's minimized windows and fall back when it is not.
    func lastMinimized(bundleID: String) -> WindowID? {
        minimizeOrder.last { $0.bundleID == bundleID }?.id
    }
}

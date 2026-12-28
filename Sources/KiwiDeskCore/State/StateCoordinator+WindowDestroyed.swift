import Foundation

/// Event fold for window destruction lifecycle events (#670).
extension StateCoordinator {
    mutating func applyWindowDestroyed(
        _ id: WindowID,
        wasMinimized: Bool,
        effects: inout AppliedEffects
    ) {
        effects.removedWindow = removalFacts(id)
        titledRulePending[id] = nil
        screenChangePlacements[id] = nil  // a fresh departure (#4451)
        departedOwners[id] = nil  // the `.windowHidden` arm re-marks
        // The holder THIS departure records, marked below once
        // the door has handed to it (#1387); a minimize records
        // nothing and marks nothing.
        var handedTo: WindowID?
        // A re-key can make a minimized id live past its record.
        if !wasMinimized { forgetMinimized(id) }
        if wasMinimized {
            // A minimize is no Desktop departure: its maximize ends
            // (#2448).
            if let home = workspaces.space(of: id),
                workspaces[home]?.maximized?.window == id
            {
                workspaces.withSpace(home) { $0.maximized = nil }
            }
            rememberedSpaces[id] = nil
            closedDepartures.remove(id)
            rememberMinimized(id)
            // A minimize puts it in the Dock, not the pocket (#2446).
            emptyPocket(id)
        } else if let space = workspaces.space(of: id) {
            rememberedSpaces[id] = .departed(space)
            rememberDepartedSlot(of: id, in: space)
            handedTo = departedSlots[id]?.handedTo
        }
        // After the pocket's half above, which decides whose the
        // flags are (#3846).
        if let window = windows[id] { parkIntent(of: window) }
        let home = workspaces.space(of: id)
        let heldFocus =
            home.map { workspaces[$0]?.focused == id }
            ?? false
        let slot = home.flatMap {
            workspaces[$0]?.windows.firstIndex(of: id)
        }
        let traveler =
            workspaces.lastFocused == id
            ? maximizedTraveler(beneath: id) : nil
        windows.remove(id)
        workspaces.remove(id)
        if let traveler { workspaces.handFocusBack(toTraveler: traveler) }
        if let home, let handedTo {
            workspaces.withSpace(home) {
                $0.markHandedBreak(of: handedTo)
            }
        }
        // Close-return focus restore for non-fullscreen/transient windows
        // (`Space.remove`, `docs/design-decisions.md`, #637, #670, #671).
        if heldFocus, let home,
            let candidate = workspaces.focusReturnCandidate,
            workspaces.space(of: candidate) == home,
            windows[candidate]?.isFullscreen == false,
            windows[candidate]?.isTransientOverlay == false
        {
            workspaces.withSpace(home) {
                $0.focused = candidate
            }
        }
        // Slot neighbor fallback skipping fullscreen members (#11, #670).
        if heldFocus, let home,
            let picked = workspaces[home]?.focused,
            windows[picked]?.isFullscreen == true,
            let members = workspaces[home]?.windows
        {
            let start = min(
                slot ?? members.count,
                members.count
            )
            let next =
                members[start...].first {
                    windows[$0]?.isFullscreen == false
                }
                ?? members[..<start].reversed().first {
                    windows[$0]?.isFullscreen == false
                }
            workspaces.withSpace(home) { $0.focused = next }
        }
    }
}

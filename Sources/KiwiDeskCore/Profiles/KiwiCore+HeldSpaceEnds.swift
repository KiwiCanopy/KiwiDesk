import Foundation

/// The holds that end without going home: one nothing is in any more
/// (#1507), and one whose profile is gone (#4612). Writes no
/// `heldSpaces` itself — that stays `KiwiCore+HeldSpaces.swift`'s.
extension KiwiCore {
    /// Ends the holds waiting for a profile `isGone` names. Each Space
    /// keeps its windows, their sizes and its icon, and is temporary
    /// under the live arrangement. Returns whether any ended. With none
    /// live nothing would be temporary and the next load would forward
    /// the Space, so the hold waits for that load; a deletion has
    /// forgotten its sizes by then.
    @discardableResult
    func releaseHolds(ofProfiles isGone: (String) -> Bool) -> Bool {
        guard let live = liveArrangement else { return false }
        var released = false
        for id in heldInBarOrder {
            guard let origin = state.heldSpaces[id],
                let owner = origin.arrangement,
                let name = owner.profileName, isGone(name)
            else { continue }
            handSizes(of: id, from: owner, to: live)
            if tiler.settings.spaceIcons[id] == nil, let icon = origin.icon {
                tiler.settings.spaceIcons[id] = icon
            }
            releaseHold(of: id)
            // No retile need follow before its last window closes.
            state.temporaryArmed.insert(id)
            released = true
            onLog("held space \(id.raw) released: '\(name)' is gone")
        }
        return released
    }

    /// Ends the holds of profiles no longer on disk: at boot, and last
    /// in each apply, which reaches the files a restored backup or a
    /// sync replaced and a deletion with nothing live.
    func releaseHoldsOfMissingProfiles() {
        let owners = state.heldSpaces.values.compactMap {
            $0.arrangement?.profileName
        }
        guard !owners.isEmpty else { return }
        let gone = profiles.missingOnDisk(Set(owners))
        if !gone.isEmpty { releaseHolds { gone.contains($0) } }
    }

    /// Retires every held Space nothing is in any more — no live
    /// member, no away member, no window remembered there that
    /// will come back (a hidden app's; a closed one will not) —
    /// #1507 ruling 4. Returns whether any retired.
    @discardableResult
    func retireEmptiedHeldSpaces() -> Bool {
        var retired = false
        for id in state.heldSpaces.keys {
            let space = state.workspaces[id]
            guard spaceHoldsNothing(id) else { continue }
            guard space != nil,
                let other = state.workspaces.allSpaces.first(where: {
                    $0.id != id
                })?.id
            else {
                endHold(of: id)
                continue
            }
            tiler.settings.removeSpace(id)
            // Still held, so its sizes' owner is its origin (#2921).
            forwardWindows(of: id, to: other)
            endHold(of: id)
            retired = true
        }
        return retired
    }
}

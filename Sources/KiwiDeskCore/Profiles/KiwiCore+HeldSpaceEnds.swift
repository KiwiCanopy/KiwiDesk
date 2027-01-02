import Foundation

/// The holds that end without going home: one nothing is in any more
/// (#1507), and one whose profile is gone (#4612). Writes no
/// `heldSpaces` itself — that stays `KiwiCore+HeldSpaces.swift`'s.
extension KiwiCore {
    /// Ends the holds waiting for a profile `isGone` names. Each Space
    /// keeps its windows and their sizes, and is temporary under the
    /// live arrangement. Returns whether any ended.
    @discardableResult
    func releaseHolds(ofProfiles isGone: (String) -> Bool) -> Bool {
        var released = false
        for id in heldInBarOrder {
            guard let owner = state.heldSpaces[id]?.arrangement,
                let name = owner.profileName, isGone(name)
            else { continue }
            handSizes(of: id, from: owner, to: liveArrangement)
            releaseHold(of: id)
            released = true
            onLog("held space \(id.raw) released: '\(name)' is gone")
        }
        return released
    }

    /// Boot's half: a hold carried for a profile no longer on disk
    /// waits for nothing.
    func releaseHoldsOfMissingProfiles() {
        guard let saved = profilesOnDisk else { return }
        releaseHolds { !saved.contains($0) }
    }

    /// The saved profiles' names, or nil where none is listed: an
    /// unreadable directory lists empty too, so that proves none gone.
    var profilesOnDisk: Set<String>? {
        let saved = Set(profiles.list())
        return saved.isEmpty ? nil : saved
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

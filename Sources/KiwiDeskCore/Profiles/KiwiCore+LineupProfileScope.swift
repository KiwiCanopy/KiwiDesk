import Foundation

/// A temporary lineup added to the live profile with its Spaces
/// (#4234), as one write of the file.
extension KiwiCore {
    /// The first number no lineup of `lineups` has as its name: what
    /// Settings' Add Lineup and a kept temporary one take (#4230).
    public static func freeLineupName(among lineups: [Lineup]) -> String {
        var number = 1
        while true {
            let name = String(number)
            if lineups.named(name) == nil { return name }
            number += 1
        }
    }

    public func canAddLineupToProfile(_ name: String) -> Bool {
        lineupScopeRefusal(of: name) == nil
    }

    /// Writes the temporary lineup named `name` and those of its
    /// Spaces the profile lacks into the live profile, under the
    /// next free lineup name, which it returns; nil where it could
    /// not.
    @discardableResult
    public func addLineupToProfile(_ name: String) -> String? {
        guard case .success(let kept) = keepLineup(name) else { return nil }
        return kept
    }

    /// Why the temporary lineup `name` cannot join the live profile.
    /// Asked before anything is written.
    func lineupScopeRefusal(of name: String) -> ProfileScopeRefusal? {
        guard let lineup = lineups.temporary.named(name) else {
            return .notATemporaryLineup
        }
        guard profiles.currentName != nil else { return .noProfile }
        // A pin lands only where a set covers these screens, and a
        // cell whose Space lost its pin is dead.
        guard lineup.count == liveScreenOrder.count,
            profiles.active?.set(matching: liveFingerprints) != nil
        else { return .otherScreens }
        for space in lineup.cells.values.sorted(by: { $0.raw < $1.raw }) {
            if let refusal = profileScopeRefusal(of: space) {
                return refusal
            }
        }
        return nil
    }

    func keepLineup(_ name: String) -> Result<String, ProfileScopeRefusal> {
        if let refusal = lineupScopeRefusal(of: name) {
            return .failure(refusal)
        }
        followTemporaryLineups()
        guard let made = lineups.temporary.named(name) else {
            return .failure(.notATemporaryLineup)
        }
        // Each Space's pin is written from where it lays out, so a
        // cell elsewhere would be stored dead.
        var kept = made.keepingCells { liveSlot(of: $1) == $0 }
        guard !kept.cells.isEmpty else { return .failure(.otherScreens) }
        kept.name = Self.freeLineupName(
            among: lineups.stored + lineups.effective
                + barMenuHooks.draftLineups()
        )
        var declared = profiles.active?.declaredSpaces ?? []
        var spaces: [LiveProfileEdit.SpaceAddition] = []
        for space in state.workspaces.allSpaces.map(\.id)
        where made.cell(of: space) != nil && !declared.contains(space) {
            spaces.append(.init(space, addition(of: space, to: declared)))
            declared.insert(space)
        }
        let wrote = writeThroughLiveProfile(
            .addLineup(kept, spaces: spaces),
            // A clean draft re-reads live at the announcement.
            applying: { lineups.keepTemporary(name, as: kept) }
        )
        guard wrote else { return .failure(.notWritten) }
        settleAddedSpaces(Set(spaces.map(\.id)))
        settleLineup()
        return .success(kept.name)
    }
}

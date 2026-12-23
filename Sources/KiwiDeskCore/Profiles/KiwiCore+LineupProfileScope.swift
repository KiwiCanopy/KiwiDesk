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
            let sets = profiles.active?.monitorSets,
            sets.contains(where: { $0.matches(liveFingerprints) })
        else { return .otherScreens }
        for space in lineup.cells.values.sorted(by: { $0.raw < $1.raw }) {
            if let refusal = profileScopeRefusal(of: space) {
                return refusal
            }
        }
        return nil
    }

    /// Writes the temporary lineup named `name` and those of its
    /// Spaces the profile lacks into the live profile, under the
    /// next free lineup name, which it returns. A stored lineup
    /// follows no Space, so each cell it writes agrees with its
    /// Space's stored pin.
    @discardableResult
    func addLineupToProfile(
        _ name: String
    ) -> Result<String, ProfileScopeRefusal> {
        followTemporaryLineups()
        if let refusal = lineupScopeRefusal(of: name) {
            return .failure(refusal)
        }
        guard let made = lineups.temporary.named(name) else {
            return .failure(.notATemporaryLineup)
        }
        // The file, for its pins: the live record holds none.
        guard
            let profile = profiles.currentName.flatMap({
                try? profiles.read(name: $0)
            })
        else { return .failure(.notWritten) }
        var declared = profile.declaredSpaces
        let pins = runtimePins(of: profile)
        var kept = made.keepingCells { slot, space in
            guard liveSlot(of: space) == slot else { return false }
            // A Space already the profile's keeps the pin it has.
            guard declared.contains(space), let pin = pins[space]
            else { return true }
            return liveScreenOrder.slot(of: ScreenAreaKey(parsing: pin))
                == slot
        }
        guard !kept.cells.isEmpty else { return .failure(.otherScreens) }
        kept.name = Self.freeLineupName(
            among: lineups.stored + lineups.effective
                + barMenuHooks.draftLineups()
        )
        var spaces: [LiveProfileEdit.SpaceAddition] = []
        for space in state.workspaces.allSpaces.map(\.id)
        where made.cell(of: space) != nil && !declared.contains(space) {
            // A move by hand leaves the pin behind (#3578).
            if kept.cell(of: space) != nil, let key = liveArea(of: space) {
                spacePins[space] = key.description
            }
            spaces.append(.init(space, addition(of: space, to: declared)))
            declared.insert(space)
        }
        let wrote = writeThroughLiveProfile(
            .addLineup(kept, spaces: spaces),
            // A clean draft re-reads live at the announcement.
            applying: {
                followRenames([lineups.keepTemporary(name, as: kept)])
            }
        )
        guard wrote else { return .failure(.notWritten) }
        settleAddedSpaces(Set(spaces.map(\.id)))
        settleLineup()
        return .success(kept.name)
    }
}

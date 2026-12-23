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
        // The file the edit lands on, so a hand edit not loaded yet
        // is judged too.
        guard
            let profile = profiles.currentName.flatMap({
                try? profiles.read(name: $0)
            })
        else { return .failure(.notWritten) }
        guard profile.set(matching: liveFingerprints) != nil else {
            return .failure(.otherScreens)
        }
        var declared = profile.declaredSpaces
        let pins = runtimePins(of: profile)
        var kept = made.keepingCells { slot, space in
            guard liveSlot(of: space) == slot else { return false }
            guard declared.contains(space) else { return true }
            // A Space already the profile's keeps the pin it has, or
            // follows the main screen.
            guard let pin = pins[space] else { return slot == mainSlot }
            return liveScreenOrder.slot(of: ScreenAreaKey(parsing: pin))
                == slot
        }
        guard !kept.cells.isEmpty else { return .failure(.movedSpaces) }
        kept.name = Self.freeLineupName(
            among: lineups.stored + lineups.effective
                + (profile.lineups ?? []) + barMenuHooks.draftLineups()
        )
        var spaces: [LiveProfileEdit.SpaceAddition] = []
        var moved: [SpaceID: String] = [:]
        for space in state.workspaces.allSpaces.map(\.id)
        where made.cell(of: space) != nil && !declared.contains(space) {
            // A move by hand leaves the pin behind (#3578).
            let area = kept.cell(of: space) == nil ? nil : liveArea(of: space)
            moved[space] = area?.description
            let pin = area.flatMap { liveScreenOrder.slot(of: $0) }
            spaces.append(
                .init(space, addition(of: space, to: declared, pin: pin))
            )
            declared.insert(space)
        }
        let wrote = writeThroughLiveProfile(
            .addLineup(kept, spaces: spaces),
            // A clean draft re-reads live at the announcement.
            applying: {
                spacePins.merge(moved) { $1 }
                followRenames([lineups.keepTemporary(name, as: kept)])
            }
        )
        guard wrote else { return .failure(.notWritten) }
        settleAddedSpaces(Set(spaces.map(\.id)))
        settleLineup()
        return .success(kept.name)
    }

    /// The slot a Space with no pin lays out in: the main screen's
    /// area 0.
    private var mainSlot: ScreenSlotKey? {
        PositionalDisplays.ordered(
            state.workspaces.allDisplays,
            mainID: PositionalDisplays.liveMainID
        ).first.flatMap {
            liveScreenOrder.slot(
                of: ScreenAreaKey(fingerprint: $0.fingerprint, areaID: 0)
            )
        }
    }
}

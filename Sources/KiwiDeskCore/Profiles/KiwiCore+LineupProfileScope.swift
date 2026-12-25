import Foundation

/// A temporary lineup added to the live profile with its Spaces
/// (#4234), as one write of the file.
extension KiwiCore {
    /// The first number no lineup of `lineups` has as its name and
    /// `taken` does not hold: what Settings' Add Lineup and a kept
    /// temporary one take (#4230).
    public static func freeLineupName(
        among lineups: [Lineup],
        besides taken: Set<String> = []
    ) -> String {
        var number = 1
        while true {
            let name = String(number)
            if lineups.named(name) == nil, !taken.contains(name) {
                return name
            }
            number += 1
        }
    }

    /// A temporary lineup as the live profile's file takes it.
    private struct LineupJoin {
        /// Its cells as `order` numbers them, under its own name.
        let kept: Lineup
        let made: Lineup
        let profile: Profile
        /// The file's order, which its pins are numbered in and the
        /// write adopts; a hand edit leaves it off the live one.
        let order: ScreenOrder
    }

    /// Why the temporary lineup `name` cannot join the live profile.
    /// Asked before anything is written.
    public func lineupScopeRefusal(of name: String) -> ProfileScopeRefusal? {
        if case .failure(let refusal) = lineupJoin(of: name) {
            return refusal
        }
        return nil
    }

    /// Judged on the file the edit lands on, read once, so a hand
    /// edit not loaded yet counts, save one of a screen's areas:
    /// a Space lies in the area it has live.
    private func lineupJoin(
        of name: String
    ) -> Result<LineupJoin, ProfileScopeRefusal> {
        guard let made = lineups.temporary.named(name) else {
            return .failure(.notATemporaryLineup)
        }
        guard let current = profiles.currentName else {
            return .failure(.noProfile)
        }
        guard made.count == liveScreenOrder.count else {
            return .failure(.otherCount)
        }
        guard let profile = try? profiles.read(name: current) else {
            return .failure(.notWritten)
        }
        // A pin lands only where a set covers these screens, and a
        // cell whose Space lost its pin is dead.
        guard profile.set(matching: liveFingerprints) != nil else {
            return .failure(.otherScreens)
        }
        for space in made.cells.values.sorted(by: { $0.raw < $1.raw }) {
            if let refusal = profileScopeRefusal(of: space) {
                return .failure(refusal)
            }
        }
        let declared = profile.declaredSpaces
        let pins = runtimePins(of: profile)
        // A Space already the profile's keeps the pin it has, or
        // follows the main screen; one off it gives its cell up
        // before the others claim theirs.
        var kept = made.keepingCells { _, space in
            guard declared.contains(space) else { return true }
            let pin = pins[space].map(ScreenAreaKey.init(parsing:))
            return liveArea(of: space) == pin ?? mainArea
        }
        kept.followSpaces(liveSlot(of:))
        kept = kept.keepingCells { liveSlot(of: $1) == $0 }
        guard !kept.cells.isEmpty else { return .failure(.movedSpaces) }
        let order = screenOrder(for: profile)
        kept.followSpaces { space in
            liveArea(of: space).flatMap { order.slot(of: $0) }
        }
        return .success(
            LineupJoin(kept: kept, made: made, profile: profile, order: order)
        )
    }

    /// Writes the temporary lineup named `name` and those of its
    /// Spaces the profile lacks into the live profile, under the
    /// next free lineup name, which it returns. A stored lineup
    /// follows no Space, so each cell it writes agrees with its
    /// Space's stored pin.
    @discardableResult
    public func addLineupToProfile(
        _ name: String
    ) -> Result<String, ProfileScopeRefusal> {
        let join: LineupJoin
        switch lineupJoin(of: name) {
        case .success(let made): join = made
        case .failure(let refusal): return .failure(refusal)
        }
        var kept = join.kept
        var declared = join.profile.declaredSpaces
        kept.name = Self.freeLineupName(
            among: lineups.stored + lineups.effective
                + (join.profile.lineups ?? []) + barMenuHooks.draftLineups(),
            // The session hides a deleted name, whoever stores it.
            besides: lineups.deleted
        )
        var spaces: [LiveProfileEdit.SpaceAddition] = []
        var moved: [SpaceID: String] = [:]
        for space in state.workspaces.allSpaces.map(\.id)
        where join.made.cell(of: space) != nil && !declared.contains(space) {
            // A move by hand leaves the pin behind (#3578), and only
            // a cell needs the two to agree.
            let old = spacePins[space].map(ScreenAreaKey.init(parsing:))
            let area = kept.cell(of: space) == nil ? old : liveArea(of: space)
            moved[space] = area?.description
            let pin = area.flatMap { join.order.slot(of: $0) }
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
        repaintLineupCell()
        return .success(kept.name)
    }

    /// The area a Space with no pin lays out in: the main screen's
    /// area 0.
    private var mainArea: ScreenAreaKey? {
        PositionalDisplays.ordered(
            state.workspaces.allDisplays,
            mainID: PositionalDisplays.liveMainID
        ).first.map {
            ScreenAreaKey(fingerprint: $0.fingerprint, areaID: 0)
        }
    }
}

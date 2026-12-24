import Foundation

/// Boot's way back to the temporary Spaces (#1790): the other
/// Space a restore creates, beside the held one (#1646), and on
/// the same ground — no arrangement write captures either.
extension KiwiCore {
    /// Re-creates each Space the snapshot recorded as temporary,
    /// ahead of the replay that files its windows — only when
    /// KiwiDesk boots into the arrangement the snapshot was taken
    /// under, since booting into another is a switch made while it
    /// was down. A number the booting arrangement declares, or a
    /// Space that already exists, is that arrangement's, so the
    /// replay files into it as it is.
    func restoreTemporarySpaces(from snapshot: StateSnapshot) {
        guard snapshot.arrangement == liveArrangement else { return }
        let declared = liveHome?.declared ?? []
        for record in snapshot.spaces {
            guard let temporary = record.temporary, record.held == nil
            else { continue }
            let id = SpaceID(record.id)
            guard !declared.contains(id), state.workspaces[id] == nil
            else { continue }
            state.workspaces.ensureSpace(id, mode: record.mode)
            if temporary.armed { state.temporaryArmed.insert(id) }
            if let pin = temporary.pin { spacePins[id] = pin }
            onLog("restart: temporary space \(id.raw)")
        }
    }

    /// The temporary lineups the snapshot recorded (#4234), under the
    /// same arrangement alone, each with the cells whose Space is
    /// still the one recorded, and its own name where that is free.
    func restoreTemporaryLineups(from snapshot: StateSnapshot) {
        guard snapshot.arrangement == liveArrangement else { return }
        // A Space the profile took in before the capture stays the
        // lineup's; one it took in since is another of that number.
        let ownThen = Set(
            snapshot.spaces.filter { $0.temporary == nil && $0.held == nil }
                .map { SpaceID($0.id) }
        )
        for recorded in snapshot.temporaryLineups ?? [] {
            var lineup = recorded.keepingCells { _, space in
                state.workspaces[space] != nil
                    && (isTemporary(space)
                        || state.heldSpaces[space] != nil
                        || ownThen.contains(space))
            }
            if !lineups.isFree(lineup.name) {
                lineup.name = lineups.freeTemporaryName {
                    Self.temporaryLineupName($0)
                }
            }
            lineups.addTemporary(lineup)
        }
    }
}

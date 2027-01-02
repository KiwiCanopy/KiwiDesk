import Foundation

extension StateCoordinator {
    /// Re-applies snapshot state. A snapshot space that no longer
    /// exists is skipped, never created (#633): the loaded
    /// config/profile is the space-set authority, and an
    /// `ensureSpace` here resurrected pruned spaces which the next
    /// save persisted — corrupting `gui.json` from a restore
    /// (#128). A held Space exists here because boot's
    /// `restoreHeldSpaces` created it ahead of the replay (#1646).
    public mutating func adopt(_ snapshot: StateSnapshot) {
        for record in snapshot.spaces {
            let space = SpaceID(record.id)
            guard let live = workspaces[space] else { continue }
            for raw in record.windows {
                let id = WindowID(raw)
                if windows[id] != nil {
                    workspaces.add(id, to: space)
                } else if case .departed? = rememberedSpaces[id] {
                    // A departure since a wake's capture is newer
                    // than it, and keeps its record (#3879).
                } else if minimizedFrom(id) != nil {
                    // So is a minimize (#4236).
                } else {
                    remember(id, in: space)
                }
            }
            if let raw = record.focused,
                windows[WindowID(raw)] != nil
            {
                workspaces.focus(WindowID(raw), in: space)
            }
            // Trigger on "the record IS a track space", not on
            // marker non-emptiness: an all-merged track space
            // captures empty/empty, and `restore` re-applies the
            // mode first (#633) — the empty write clears the
            // mode-entry seed back to the captured single track.
            if record.mode == .track
                || !record.trackBreaks.isEmpty
            {
                workspaces.withSpace(space) {
                    $0.trackBreaks = Set(
                        record.trackBreaks.map(WindowID.init)
                    )
                }
            }
            // Re-filing dropped the sizes. A wake's replay is no
            // departure, so the live ones stand (#4236).
            workspaces.withSpace(space) { $0.keepWindowSizes(of: live) }
            let row = record.windows.map(WindowID.init)
            rankRestoredRow(row, in: space)
            let pending = record.pending.map(WindowID.init)
            seatTrackedPending(pending, in: space, after: row.count)
            refilePending(pending, in: space, rankedFrom: row.count)
            adoptSession(record, in: space)
            adoptColumns(of: record, in: space)
        }
        for record in snapshot.windows {
            adoptSession(of: record)
            adoptStopFloat(of: record)
        }
        adoptPocket(snapshot.pocket)
        if let active = snapshot.activeSpace,
            workspaces[SpaceID(active)] != nil
        {
            workspaces.activate(SpaceID(active))
        }
    }

    /// Captures the current state for later restoration.
    public func snapshot() -> StateSnapshot {
        StateSnapshot(
            windows: windows.all.map {
                StateSnapshot.WindowRecord(
                    id: $0.id,
                    frame: $0.frame,
                    app: $0.appBundleID,
                    title: $0.title
                )
            } + owedFrameRecords(),
            spaces: workspaces.allSpaces.map { spaceRecord(of: $0) },
            activeSpace: workspaces.activeSpace?.raw
        )
    }
}

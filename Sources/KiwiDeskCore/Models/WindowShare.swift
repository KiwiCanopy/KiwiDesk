import Foundation

/// The sizes a resize gave one window, kept on its departure record
/// while it is away from its row (#4236).
public struct WindowShare: Codable, Sendable, Equatable {
    /// The layout they divide: another one's sizes never apply.
    var mode: LayoutMode
    var stackWeight: Double?
    var runSize: RunSize?
    /// Its column's width, where no member took it over.
    var trackWeight: Double?

    var isEmpty: Bool {
        stackWeight == nil && runSize == nil && trackWeight == nil
    }

    /// This share without what `ended` ends for `window`; nil where
    /// nothing is left.
    func without(
        _ ended: HeldRow.Ended,
        of window: WindowID
    ) -> WindowShare? {
        var out = self
        if ended.alone.contains(window) {
            out.stackWeight = nil
            out.runSize = nil
        }
        if ended.widths { out.trackWeight = nil }
        return out.isEmpty ? nil : out
    }

    /// The in-place payload's keys (`SpaceSession.awayShares`).
    private enum CodingKeys: String, CodingKey {
        case mode
        case stackWeight = "stack_weight"
        case runSize = "run_size"
        case trackWeight = "track_weight"
    }
}

extension Space {
    /// `window`'s sizes as it departs. A column's width that moves
    /// to a successor stays there, so a resize meanwhile counts.
    func departingShare(of window: WindowID) -> WindowShare {
        WindowShare(
            mode: mode,
            stackWeight: stackWeights[window],
            runSize: runSizes[window],
            trackWeight: handOffTarget(of: window) == nil
                ? trackWeights[window] : nil
        )
    }

    /// Gives a returned window its sizes back. A column's width goes
    /// to a head that did not take one back from its holder.
    mutating func takeShareBack(_ share: WindowShare, for window: WindowID) {
        guard share.mode == mode, windows.contains(window) else { return }
        stackWeights[window] = share.stackWeight
        runSizes[window] = share.runSize
        if trackBreaks.contains(window), trackWeights[window] == nil {
            trackWeights[window] = share.trackWeight
        }
    }

    /// Takes the per-window sizes of `other`, this Space before its
    /// row was filed again, for the windows still in it; a width only
    /// where its window still heads the column it did.
    mutating func keepWindowSizes(of other: Space) {
        guard other.mode == mode else { return }
        let members = Set(windows)
        stackWeights = other.stackWeights.filter { members.contains($0.key) }
        runSizes = other.runSizes.filter { members.contains($0.key) }
        handedBreaks = other.handedBreaks.filter {
            members.contains($0) && trackBreaks.contains($0)
        }
        trackWeights = other.trackWeights.filter {
            members.contains($0.key)
                && (trackBreaks.contains($0.key)
                    || !other.trackBreaks.contains($0.key))
        }
    }
}

/// The shares of windows away from their row (#4236).
extension StateCoordinator {
    /// Records `id`'s sizes on its fresh departure record. A width
    /// `id` only held for a departed head goes back to that head's
    /// record, since a handed break is never handed on (#1387).
    mutating func rememberShare(of id: WindowID, in space: SpaceID) {
        guard let row = workspaces[space] else { return }
        var share = row.departingShare(of: id)
        if let width = share.trackWeight,
            row.breakProvenance(of: id) == .handed,
            returnWidth(width, toHeadOf: id, mode: row.mode)
        {
            share.trackWeight = nil
        }
        departedSlots[id]?.share = share.isEmpty ? nil : share
    }

    /// Ends the loan `holder` had in `space`, ahead of a move that
    /// drops the break: the width goes back to its head.
    mutating func returnLentWidth(heldBy holder: WindowID, in space: SpaceID) {
        guard let row = workspaces[space] else { return }
        returnLentWidth(heldBy: holder, in: row)
        // A trade hands the holder's sizes to the window coming in.
        guard row.breakProvenance(of: holder) == .handed else { return }
        workspaces.withSpace(space) { $0.trackWeights[holder] = nil }
    }

    /// As above, from the row as it was before the move.
    mutating func returnLentWidth(heldBy holder: WindowID, in row: Space) {
        guard row.breakProvenance(of: holder) == .handed else { return }
        if let width = row.trackWeights[holder] {
            _ = returnWidth(width, toHeadOf: holder, mode: row.mode)
        }
        forgetLoans(to: holder)
    }

    /// Gives `width` back to the record of the head that lent its
    /// column to `holder`; false where none did.
    private mutating func returnWidth(
        _ width: Double,
        toHeadOf holder: WindowID,
        mode: LayoutMode
    ) -> Bool {
        func owed(_ share: WindowShare?) -> WindowShare {
            var out = share ?? WindowShare(mode: mode)
            out.trackWeight = width
            return out
        }
        if let head = departedSlots.first(where: {
            $0.value.handedTo == holder
        })?.key {
            let share = owed(departedSlots[head]?.share)
            departedSlots[head]?.share = share
            return true
        }
        guard
            let index = pocket.firstIndex(where: {
                $0.place?.handedTo == holder
            })
        else { return false }
        let share = owed(pocket[index].place?.share)
        pocket[index].place?.share = share
        return true
    }

    /// Drops the sizes of every window away from `space`, as
    /// `reset_layout_sizing` drops its row's.
    mutating func forgetDepartedShares(in space: SpaceID) {
        for id in departedSlots.keys
        where windows[id] == nil && rememberedSpaces[id]?.space == space {
            departedSlots[id]?.share = nil
        }
        for index in pocket.indices where pocket[index].place?.space == space {
            pocket[index].place?.share = nil
        }
    }

    /// Ends the sizes the `away` windows of a row left with, as
    /// `endingEmptySizes` ends its members' (#4236).
    mutating func endAwayShares(_ ended: HeldRow.Ended, of away: [WindowID]) {
        for id in away {
            let share = departedSlots[id]?.share?.without(ended, of: id)
            departedSlots[id]?.share = share
        }
        for index in pocket.indices where away.contains(pocket[index].window) {
            let slot = pocket[index]
            pocket[index].place?.share =
                slot.place?.share?.without(ended, of: slot.window)
        }
    }

    /// The windows away from `space` that headed a Track column no
    /// live window heads now, for the in-place capture.
    func departedHeads(in space: SpaceID) -> [WindowID] {
        departedSlots.filter {
            $0.value.trackBreak == .head
                && ($0.value.handedTo.map { windows[$0] == nil } ?? true)
                && windows[$0.key] == nil
                && rememberedSpaces[$0.key]?.space == space
        }.keys.sorted { $0.raw < $1.raw }
    }

    /// The sizes of `space`'s windows that are away, for the
    /// in-place capture.
    func departedShares(in space: SpaceID) -> [WindowID: WindowShare] {
        departedSlots.compactMapValues(\.share).filter {
            windows[$0.key] == nil && rememberedSpaces[$0.key]?.space == space
        }
    }

    /// Takes those columns and sizes back after a replay filed the
    /// windows: one still away on its record, one the boot scan found
    /// in its row.
    mutating func adoptDepartedShares(
        of record: StateSnapshot.SpaceRecord,
        in space: SpaceID
    ) {
        for id in (record.session?.awayHeads ?? []).map(WindowID.init) {
            if windows[id] != nil {
                workspaces.withSpace(space) {
                    guard $0.mode == .track, $0.windows.contains(id)
                    else { return }
                    $0.trackBreaks.insert(id)
                }
            } else if rememberedSpaces[id]?.space == space {
                departedSlots[id]?.trackBreak = .head
            }
        }
        for (raw, share) in record.session?.awayShares ?? [:] {
            let id = WindowID(raw)
            if windows[id] != nil {
                workspaces.withSpace(space) {
                    $0.takeShareBack(share, for: id)
                }
            } else if rememberedSpaces[id]?.space == space {
                departedSlots[id]?.share = share
            }
        }
    }
}

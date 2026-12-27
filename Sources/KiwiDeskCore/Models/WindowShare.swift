import Foundation

/// The sizes a resize gave one window, kept on its departure record
/// while it is away from its row (#4236).
struct WindowShare: Sendable, Equatable {
    /// The layout they divide: another one's sizes never apply.
    var mode: LayoutMode
    var stackWeight: Double?
    var runSize: RunSize?
    /// Its column's width, where no member took it over.
    var trackWeight: Double?

    var isEmpty: Bool {
        stackWeight == nil && runSize == nil && trackWeight == nil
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
}

/// The shares of windows away from their row (#4236).
extension StateCoordinator {
    /// Records `id`'s sizes on its fresh departure record. A width
    /// `id` only held for a departed head goes back to that head's
    /// record, since a handed break is never handed on (#1387).
    mutating func rememberShare(of id: WindowID, in space: SpaceID) {
        guard let row = workspaces[space] else { return }
        var share = row.departingShare(of: id)
        if share.trackWeight != nil, row.breakProvenance(of: id) == .handed,
            let head = departedSlots.first(where: {
                $0.value.handedTo == id
            })?.key
        {
            var owed =
                departedSlots[head]?.share ?? WindowShare(mode: row.mode)
            owed.trackWeight = share.trackWeight
            departedSlots[head]?.share = owed
            share.trackWeight = nil
        }
        departedSlots[id]?.share = share.isEmpty ? nil : share
    }

    /// Drops the sizes of every window away from `space`, as
    /// `reset_layout_sizing` drops its row's.
    mutating func forgetDepartedShares(in space: SpaceID) {
        for id in departedSlots.keys
        where windows[id] == nil && rememberedSpaces[id]?.space == space {
            departedSlots[id]?.share = nil
        }
    }
}

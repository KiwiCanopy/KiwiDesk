import Foundation

/// The shared Scrolling columns of windows that are away (#4619),
/// each label on its window's departure or pocket record.
extension StateCoordinator {
    /// Whether a window new to `space` shares its focused column.
    func joinsFocusedColumn(in space: SpaceID) -> Bool {
        (scrollingParams.override[space] ?? ScrollingOverride())
            .resolved(onto: scrollingParams)
            .joinsFocusedColumn
    }

    /// The labels of `space`'s windows that are away.
    func departedColumns(in space: SpaceID) -> [WindowID: ColumnID] {
        departedSlots.compactMapValues(\.column).filter {
            windows[$0.key] == nil
                && rememberedSpaces[$0.key]?.space == space
        }
    }

    /// Drops them, where `space`'s row no longer has shared columns
    /// to come back to: another layout, or the setting off.
    mutating func forgetDepartedColumns(in space: SpaceID) {
        for id in departedSlots.keys
        where rememberedSpaces[id]?.space == space {
            departedSlots[id]?.column = nil
        }
        for index in pocket.indices where pocket[index].place?.space == space {
            pocket[index].place?.column = nil
        }
    }

    /// Puts a snapshot's labels back after its row: on a member in
    /// the Space, on the record of a window still away. Where the
    /// replay left another layout live, they name nothing.
    mutating func adoptColumns(
        of record: StateSnapshot.SpaceRecord,
        in space: SpaceID
    ) {
        guard workspaces[space]?.mode == record.mode else { return }
        adoptColumns(
            Dictionary(
                uniqueKeysWithValues: (record.sharedColumns ?? [:]).map {
                    (WindowID($0.key), $0.value)
                }
            ),
            in: space
        )
    }

    /// Every label of `space`'s row: its members', and those of its
    /// windows that are away or in the pocket.
    func allColumns(of space: SpaceID) -> [WindowID: ColumnID] {
        var columns = departedColumns(in: space)
        for entry in pocket where entry.place?.space == space {
            columns[entry.window] = entry.place?.column
        }
        return columns.merging(workspaces[space]?.sharedColumns ?? [:]) {
            $1
        }
    }

    mutating func adoptColumns(
        _ columns: [WindowID: ColumnID],
        in space: SpaceID
    ) {
        for (id, column) in columns {
            if let index = pocket.firstIndex(where: {
                $0.window == id && $0.place?.space == space
            }) {
                pocket[index].place?.column = column
            } else if windows[id] == nil {
                guard rememberedSpaces[id]?.space == space else { continue }
                departedSlots[id]?.column = column
            } else if workspaces[space]?.windows.contains(id) == true {
                workspaces.withSpace(space) { $0.label(id, column) }
            }
        }
        // A window the record does not know can stand between two mates.
        let row = workspaces[space].map(localTiledMembers) ?? []
        workspaces.withSpace(space) { $0.gatherColumns(around: row) }
    }
}

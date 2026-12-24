/// A row and the rows in the well under it (#4152 ▸ Ruling 11).
struct SettingWellGroup: Hashable {
    let head: SettingKey
    /// Empty when nothing drawn depends on `head`.
    var well: [SettingKey] = []
}

/// Folds an ordered row list into its wells, from the census's
/// `wellParent`.
enum SettingWells {
    /// `rows` in order, each dependent row in the well of the row
    /// before it. A row whose parent does not lead the group before
    /// it heads its own group, so no row is ever lost.
    static func groups(
        _ rows: [SettingKey],
        placement: (SettingKey) -> SettingPlacement = {
            $0.placement
        }
    ) -> [SettingWellGroup] {
        var groups: [SettingWellGroup] = []
        for key in rows {
            if let last = groups.indices.last,
                placement(key).wellParent == groups[last].head
            {
                groups[last].well.append(key)
            } else {
                groups.append(SettingWellGroup(head: key))
            }
        }
        return groups
    }
}

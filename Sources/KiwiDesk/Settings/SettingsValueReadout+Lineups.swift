import KiwiDeskCore

/// The lineups' diff rows (#3821): one per lineup added, removed,
/// renamed or edited, and one for a new order alone. A cell a Space
/// rename or deletion moved is that Space's row, not a lineup's.
extension SettingsValueReadout {
    static func lineupRows(
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        let base = L("diff.label.lineup", "Lineup")
        let saved = old.lineups(followingSpacesOf: new)
        let drafted = new.lineups
        let renames = drafted.renames(since: saved)
        func note(_ name: String, _ note: String) -> SettingsDiffRow {
            .note(
                census,
                instance: name,
                label: instanceLabel(base, name),
                note: note
            )
        }
        var rows: [SettingsDiffRow] = []
        for lineup in drafted {
            if let was = renames[lineup.name] {
                rows.append(
                    .change(
                        census,
                        instance: lineup.name,
                        label: instanceLabel(
                            NamedRow.lineup.fieldName,
                            lineup.name
                        ),
                        old: was,
                        new: lineup.name
                    )
                )
            } else if let before = saved.named(lineup.name) {
                if before != lineup {
                    rows.append(note(lineup.name, editedNote))
                }
            } else {
                rows.append(note(lineup.name, addedNote))
            }
        }
        let renamed = Set(renames.values)
        for lineup in saved
        where drafted.named(lineup.name) == nil
            && !renamed.contains(lineup.name)
        {
            rows.append(note(lineup.name, removedNote))
        }
        if rows.isEmpty, saved.map(\.name) != drafted.map(\.name) {
            rows.append(
                .note(
                    census,
                    label: SettingsCatalog.spaces.lineupsCard.text,
                    note: editedNote
                )
            )
        }
        return rows
    }
}

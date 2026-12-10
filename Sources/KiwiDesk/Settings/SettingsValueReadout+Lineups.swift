import KiwiDeskCore

/// The lineups' diff rows (#3821): one per lineup added, removed,
/// renamed or edited, and one for a new order alone. A cell a Space
/// rename or deletion moved is that Space's row, not a lineup's:
/// `old` is `SettingsModel.diffBaseline`, and `renamed` the draft's
/// log, stored name → draft name.
extension SettingsValueReadout {
    static func lineupRows(
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig,
        renamed: [String: String]
    ) -> [SettingsDiffRow] {
        let base = L("diff.label.lineup", "Lineup")
        let saved = old.lineups
        let drafted = new.lineups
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
            let stored = renamed.storedName(of: lineup.name)
            let before = stored.flatMap(saved.named)
            if let was = before?.name, was != lineup.name {
                var row = SettingsDiffRow.change(
                    census,
                    instance: lineup.name,
                    label: instanceLabel(
                        NamedRow.lineup.fieldName,
                        lineup.name
                    ),
                    old: was,
                    new: lineup.name
                )
                // Another lineup holds the saved name: no way back.
                if drafted.named(was) != nil { row.revert = .none }
                rows.append(row)
            } else if let before {
                if before != lineup {
                    rows.append(note(lineup.name, editedNote))
                }
            } else {
                rows.append(note(lineup.name, addedNote))
            }
        }
        let kept = Set(drafted.compactMap { renamed.storedName(of: $0.name) })
        for lineup in saved where !kept.contains(lineup.name) {
            var row = note(lineup.name, removedNote)
            if drafted.named(lineup.name) != nil {
                row.id += "#removed"
                row.revert = .none
            }
            rows.append(row)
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

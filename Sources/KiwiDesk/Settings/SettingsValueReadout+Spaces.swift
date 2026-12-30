import KiwiDeskCore

/// Spaces settings diff readout rows for SettingsValueReadout.
extension SettingsValueReadout {
    static func spacesRows(
        _ key: SpacesKey,
        old: GuiConfig,
        new: GuiConfig,
        renamed: [SpaceID: SpaceID]
    ) -> [SettingsDiffRow] {
        let census = SettingKey.spaces(key)
        switch key {
        case .spaceList:
            return spacesListRows(
                census,
                old: old,
                new: new,
                renamed: renamed
            )
        case .spacesName:
            return spacesRenameRows(census, new: new, renamed: renamed)
        case .spaceModes:
            return spacesModeRows(census, old: old, new: new)
        case .spaceIcon:
            return spacesIconRows(census, old: old, new: new)
        case .fallbackSpace:
            return [
                .change(
                    census,
                    label: L(
                        "diff.label.fallback_space",
                        "Fallback Space"
                    ),
                    old: old.fallbackSpace?.raw ?? unset,
                    new: new.fallbackSpace?.raw ?? unset
                )
            ]
        case .lineups:
            return []  // `rows` sends it to `lineupRows`.
        case .spaceOverrideResetActive, .spaceOverrideResetAll,
            .spacesDelete, .spacesAddToProfile:
            // "(action)" ids are skipped by `censusBases()` — no
            // change ever resolves to them.
            return []
        }
    }

    /// Structural diff rows for spaces list changes.
    private static func spacesListRows(
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig,
        renamed: [SpaceID: SpaceID]
    ) -> [SettingsDiffRow] {
        let base = L("diff.label.space_list", "Spaces")
        let saved = RenameLog(renamed).inverted.names
        let oldSet = Set(old.spaces)
        let newSet = Set(new.spaces)
        var rows: [SettingsDiffRow] = []
        for space in new.spaces where !oldSet.contains(space) {
            rows.append(
                .note(
                    census,
                    instance: space.raw,
                    label: instanceLabel(base, space.raw),
                    note: addedNote
                )
            )
        }
        for gone in old.spaces where !newSet.contains(gone) {
            let space = saved[gone] ?? gone
            rows.append(
                .note(
                    census,
                    instance: space.raw,
                    label: instanceLabel(base, space.raw),
                    note: removedNote
                )
            )
        }
        if rows.isEmpty, old.spaces != new.spaces {
            rows.append(
                .note(census, label: base, note: editedNote)
            )
        }
        return rows
    }

    /// One row per rename the draft logged (#4435), never read off the
    /// two lists, which have the new names on both sides.
    private static func spacesRenameRows(
        _ census: SettingKey,
        new: GuiConfig,
        renamed: [SpaceID: SpaceID]
    ) -> [SettingsDiffRow] {
        let saved = RenameLog(renamed).inverted.names
        return new.spaces.compactMap { space in
            guard let stored = saved[space] else { return nil }
            var row = SettingsDiffRow.change(
                census,
                instance: space.raw,
                label: spaceNameLabel(space),
                old: stored.raw,
                new: space.raw
            )
            row.revert = .spaceName(stored: stored, page: space)
            return row
        }
    }

    static func spaceNameLabel(_ space: SpaceID) -> String {
        instanceLabel(L("diff.label.space_name", "Space name"), space.raw)
    }

    /// Diff rows for space layout mode assignments
    /// (`SpaceModeMenu`).
    private static func spacesModeRows(
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        let base = L("diff.label.space_mode", "Layout mode")
        // The one edited-space answer, shared with the diff's
        // attribution and with the Save's partial apply (#1179):
        // the pill is the draft's one narrator, so a row it does
        // not list must not be a row a Save writes.
        let touched = SettingsDraftDiff.editedSpaceModes(
            config: new,
            cleanConfig: old
        )
        .sorted { $0.raw < $1.raw }
        return touched.map { space in
            SettingsDiffRow.change(
                census,
                instance: space.raw,
                label: instanceLabel(base, space.raw),
                old: (old.spaceModes[space] ?? .bsp).displayName,
                new: (new.spaceModes[space] ?? .bsp).displayName
            )
        }
    }

    /// Diff rows for space icon assignments (#68).
    private static func spacesIconRows(
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        let base = L("diff.label.space_icon", "Space icon")
        let o = old.settings.spaceIcons
        let n = new.settings.spaceIcons
        let touched = Set(o.keys).union(n.keys)
            .filter { o[$0] != n[$0] }
            .sorted { $0.raw < $1.raw }
        return touched.map { space in
            SettingsDiffRow.change(
                census,
                instance: space.raw,
                label: instanceLabel(base, space.raw),
                old: o[space] ?? unset,
                new: n[space] ?? unset
            )
        }
    }
}

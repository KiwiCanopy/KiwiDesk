import CoreGraphics
import KiwiDeskCore

/// Gaps settings diff readout generators.
extension SettingsValueReadout {
    static func gapsRows(
        _ key: GapsKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        let census = SettingKey.gaps(key)
        let oldGaps = old.settings.gapsGlobal
        let newGaps = new.settings.gapsGlobal
        switch key {
        case .outerTop:
            return [
                edgeRow(
                    census,
                    oldGaps.outer.top,
                    newGaps.outer.top
                )
            ]
        case .outerBottom:
            return [
                edgeRow(
                    census,
                    oldGaps.outer.bottom,
                    newGaps.outer.bottom
                )
            ]
        case .outerLeft:
            return [
                edgeRow(
                    census,
                    oldGaps.outer.left,
                    newGaps.outer.left
                )
            ]
        case .outerRight:
            return [
                edgeRow(
                    census,
                    oldGaps.outer.right,
                    newGaps.outer.right
                )
            ]
        case .innerHorizontal:
            return [
                edgeRow(
                    census,
                    oldGaps.inner.horizontal,
                    newGaps.inner.horizontal
                )
            ]
        case .innerVertical:
            return [
                edgeRow(
                    census,
                    oldGaps.inner.vertical,
                    newGaps.inner.vertical
                )
            ]
        case .outerBorder:
            return bordersOnOffRow(
                census,
                oldGaps.border.outer,
                newGaps.border.outer
            )
        case .innerBorder:
            return bordersOnOffRow(
                census,
                oldGaps.border.inner,
                newGaps.border.inner
            )
        case .outer:
            return groupRow(census, .outer, oldGaps, newGaps)
        case .inner:
            return groupRow(census, .inner, oldGaps, newGaps)
        case .perSpaceOverride:
            return overrideRows(
                census,
                old: old.settings.gapsOverride,
                new: new.settings.gapsOverride
            )
        }
    }

    private static func edgeRow(
        _ census: SettingKey,
        _ old: CGFloat,
        _ new: CGFloat
    ) -> SettingsDiffRow {
        .change(
            census,
            label: label(for: census),
            old: points(old),
            new: points(new)
        )
    }

    private static func groupRow(
        _ census: SettingKey,
        _ group: GapGroup,
        _ old: GapSetting,
        _ new: GapSetting
    ) -> [SettingsDiffRow] {
        [
            .change(
                census,
                label: label(for: census),
                old: unified(group, in: old),
                new: unified(group, in: new)
            )
        ]
    }

    /// A group's one value: the choice's name while it follows the
    /// border, "mixed" while its edges differ, else the number.
    private static func unified(
        _ group: GapGroup,
        in setting: GapSetting
    ) -> String {
        if setting.follows(group) { return GapsBordersGateHelp.borderWidth }
        if setting.differs(group) { return L("diff.value.mixed", "mixed") }
        return points(
            Gaps(outer: setting.outer, inner: setting.inner).shown(group)
        )
    }

    /// A structural row per space whose override was added,
    /// removed or edited — the instance is the space's own
    /// name, which IS its display label everywhere.
    private static func overrideRows(
        _ census: SettingKey,
        old: [SpaceID: GapSetting],
        new: [SpaceID: GapSetting]
    ) -> [SettingsDiffRow] {
        let base = L("diff.label.gap_override", "Gap override")
        var rows: [SettingsDiffRow] = []
        let touched = Set(old.keys).union(new.keys)
            .filter { old[$0] != new[$0] }
            .sorted { $0.raw < $1.raw }
        for space in touched {
            let note: String
            if old[space] == nil {
                note = addedNote
            } else if new[space] == nil {
                note = removedNote
            } else {
                note = editedNote
            }
            rows.append(
                .note(
                    census,
                    instance: space.raw,
                    label: instanceLabel(base, space.raw),
                    note: note
                )
            )
        }
        return rows
    }
}

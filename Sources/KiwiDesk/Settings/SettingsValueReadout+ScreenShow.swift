import KiwiDeskCore

/// A bar's per-screen and per-area edge and Show in the diff (#1948,
/// #3517 ruling 30), split from `SettingsValueReadout+KiwiShelf.swift`.
extension SettingsValueReadout {
    /// One row per screen or area whose Show changed, labelled with
    /// the bar's per-screen label and the key's screen, each side
    /// the screen's stored value, else `absent`'s words: that it
    /// follows All screens, or Inherit for a layout's App Bar
    /// (#3618, #4152 ▸ lane 6).
    static func screenShowRows(
        _ census: SettingKey,
        _ old: [String: ShelfVisibility],
        _ new: [String: ShelfVisibility],
        absent: String,
        order: ScreenOrder?,
        shares: [String: ScreenShares]
    ) -> [SettingsDiffRow] {
        let base = label(for: census)
        let name: (ShelfVisibility?) -> String = { value in
            guard let value else { return absent }
            return AppBarOptions.visibility.first { $0.0 == value }?.1 ?? ""
        }
        return Set(old.keys).union(new.keys)
            .filter { old[$0] != new[$0] }
            .sorted()
            .map { key in
                .change(
                    census,
                    instance: key,
                    label: instanceLabel(
                        base,
                        slotWords(key, order, shares)
                    ),
                    old: name(old[key]),
                    new: name(new[key])
                )
            }
    }

    /// One row per screen or area whose own edge changed (#1948,
    /// #3517), under its bar's edge label and its Screen N (#3647),
    /// each side its own edge, else that it follows All screens.
    static func screenEdgeRows<Bar: ScreenEdged>(
        _ census: SettingKey,
        bar: KiwiShelfKey,
        _ old: Bar,
        _ new: Bar,
        order: ScreenOrder?,
        shares: [String: ScreenShares]
    ) -> [SettingsDiffRow] {
        let base = label(for: .kiwishelf(bar))
        let name: (AppBarEdge?) -> String = { edge in
            guard let edge else { return SettingsModel.followsAll }
            return AppBarOptions.edge.first { $0.0 == edge }?.1 ?? ""
        }
        let screens = Set(old.edgeOverride.keys)
            .union(new.edgeOverride.keys)
        return
            screens
            .filter { old.edgeOverride[$0] != new.edgeOverride[$0] }
            .sorted()
            .map { screen in
                .change(
                    census,
                    instance: screen,
                    label: instanceLabel(
                        base,
                        slotWords(screen, order, shares)
                    ),
                    old: name(old.edgeOverride[screen]),
                    new: name(new.edgeOverride[screen])
                )
            }
    }

    /// A per-screen key's words, "Screen N" or "Screen N – Left"
    /// (#3647 ▸ lane 3c); a key that is no number reads as stored.
    static func slotWords(
        _ key: String,
        _ order: ScreenOrder?,
        _ shares: [String: ScreenShares]
    ) -> String {
        ScreenSlotKey(parsing: key).map { screenWords($0, order, shares) }
            ?? key
    }
}

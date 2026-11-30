import Foundation
import KiwiDeskCore

/// Screens settings diff readout generators.
extension SettingsValueReadout {
    static func screensRows(
        _ key: ScreensKey,
        old: GuiConfig,
        new: GuiConfig,
        orders: (old: ScreenOrder?, new: ScreenOrder?) = (nil, nil)
    ) -> [SettingsDiffRow] {
        let census = SettingKey.screens(key)
        switch key {
        case .spacePins:
            // Each side worded in its own order and splits.
            return screensPinRows(
                census,
                old: old.spacePins.mapValues {
                    screenWords($0, orders.old, old.settings.displayAreas)
                },
                new: new.spacePins.mapValues {
                    screenWords($0, orders.new, new.settings.displayAreas)
                }
            )
        case .mainSpaces:
            return screensMainRows(
                census,
                old: old.mainSpaces,
                new: new.mainSpaces
            )
        case .displayAreas:
            return screensAreaRows(
                census,
                old: old.settings.displayAreas,
                new: new.settings.displayAreas,
                orders: orders
            )
        case .orphanPinClear, .fingerprints,
            .placementUnavailable, .screenNumbers, .defaultProfile:
            // no model path — never booked by the diff
            return []
        }
    }

    /// One row per re-pinned space, naming the stored screen number
    /// as "Screen N" (#3647), an area pin as "Screen N – Area k".
    private static func screensPinRows(
        _ census: SettingKey,
        old: [SpaceID: String],
        new: [SpaceID: String]
    ) -> [SettingsDiffRow] {
        let base = L("diff.label.space_pin", "Screen pin")
        let touched = Set(old.keys).union(new.keys)
            .filter { old[$0] != new[$0] }
            .sorted { $0.raw < $1.raw }
        return touched.map { space in
            .change(
                census,
                instance: space.raw,
                label: instanceLabel(base, space.raw),
                old: old[space] ?? unset,
                new: new[space] ?? unset
            )
        }
    }

    /// A stored pin's words: "Screen N", and an area pin "Screen N –
    /// Left", its area worded on the screen holding N in `order`.
    static func screenWords(
        _ slot: ScreenSlotKey,
        _ order: ScreenOrder?,
        _ shares: [String: ScreenShares]
    ) -> String {
        let screen = L("monitor_card.number_badge", "Screen %1$d", slot.number)
        guard slot.areaID > 0 else { return screen }
        guard let key = order?.runtimeKey(of: slot) else {
            // No screen holds N: the area's stored name, else its
            // place in the stored split, else its number.
            let whole = ScreenShares.whole
            let split = shares[slot.screen.description]?
                .resolved(width: whole, height: whole)
            let area =
                split?.areas.first { $0.id == slot.areaID }?.name
                ?? split?.positions[slot.areaID].map {
                    ScreenAreaWords.position($0)
                }
                ?? ScreenAreaWords.position(.numbered(slot.areaID + 1))
            return L("monitors.split.name", "%1$@ – %2$@", screen, area)
        }
        return SettingsModel.perScreenName(
            screen: screen,
            key: key.description,
            splits: shares.splits(
                order: order ?? ScreenOrder([]),
                floors: .unfloored
            )
        )
    }

    /// One row per screen whose split changed (#3517), each side
    /// read as its areas in reading order — id, name and size — so
    /// a re-split that changes only ids, or a rename, never reads
    /// alike on both sides.
    /// Keyed by screen number (#3647 ▸ lane 3): each side's sizes
    /// on the screen its own order gives the number, in shares where
    /// none holds it.
    private static func screensAreaRows(
        _ census: SettingKey,
        old: [String: ScreenShares],
        new: [String: ScreenShares],
        orders: (old: ScreenOrder?, new: ScreenOrder?)
    ) -> [SettingsDiffRow] {
        let base = L("monitors.areas.label", "Screen areas")
        let touched = Set(old.keys).union(new.keys)
            .filter { old[$0] != new[$0] }
            .sorted()
        return touched.map { key in
            let slot = ScreenSlotKey(parsing: key)
            let number = slot?.number ?? 0
            return .change(
                census,
                instance: key,
                label: instanceLabel(
                    base,
                    L("monitor_card.number_badge", "Screen %1$d", number)
                ),
                old: old[key].map { sizes($0, slot, orders.old) } ?? unset,
                new: new[key].map { sizes($0, slot, orders.new) } ?? unset
            )
        }
    }

    /// Each side read on the screen its own order gives the number;
    /// where none holds it, in shares of the screen (‰).
    private static func sizes(
        _ shares: ScreenShares,
        _ slot: ScreenSlotKey?,
        _ order: ScreenOrder?
    ) -> String {
        guard let slot,
            let key = order?.runtimeKey(of: slot),
            let split = shares.resolved(on: key.fingerprint)
        else { return shareSizes(shares) }
        return areaSizes(split)
    }

    private static func shareSizes(_ shares: ScreenShares) -> String {
        ScreenArea.readingOrder(shares.areas)
            .map { area in
                if let name = area.name {
                    return L(
                        "diff.value.screen_area_share.named",
                        "#%1$d “%2$@” %3$d‰×%4$d‰",
                        area.id,
                        name,
                        area.w,
                        area.h
                    )
                }
                return L(
                    "diff.value.screen_area_share",
                    "#%1$d %2$d‰×%3$d‰",
                    area.id,
                    area.w,
                    area.h
                )
            }
            .joined(separator: " · ")
    }

    private static func areaSizes(_ split: ScreenSplit) -> String {
        ScreenArea.readingOrder(split.areas)
            .map { area in
                if let name = area.name {
                    return L(
                        "diff.value.screen_area.named",
                        "#%1$d “%2$@” %3$d×%4$d",
                        area.id,
                        name,
                        area.w,
                        area.h
                    )
                }
                return L(
                    "diff.value.screen_area",
                    "#%1$d %2$d×%3$d",
                    area.id,
                    area.w,
                    area.h
                )
            }
            .joined(separator: " · ")
    }

    /// Diff rows for spaces joining or leaving the follows-main set.
    private static func screensMainRows(
        _ census: SettingKey,
        old: Set<SpaceID>,
        new: Set<SpaceID>
    ) -> [SettingsDiffRow] {
        let base = label(for: census)
        let touched = old.symmetricDifference(new)
            .sorted { $0.raw < $1.raw }
        return touched.map { space in
            .note(
                census,
                instance: space.raw,
                label: instanceLabel(base, space.raw),
                note: new.contains(space)
                    ? addedNote : removedNote
            )
        }
    }
}

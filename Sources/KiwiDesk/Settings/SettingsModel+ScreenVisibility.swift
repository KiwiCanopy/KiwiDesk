import KiwiDeskCore
import SwiftUI

/// Which bar a screen's or area's Show belongs to (#3517 ruling
/// 30): the Space Bar's one map, or the App Bar's, which each
/// hosting layout holds for itself (#3618).
enum ScreenShowBar {
    case space
    case app
}

/// A bar's own Show row: the Space Bar's, or one layout's App Bar's.
enum BarShowRow {
    case spaceBar
    case appBar(LayoutMode)

    /// The bar the row belongs to.
    var bar: ScreenShowBar {
        if case .appBar = self { return .app }
        return .space
    }

    /// The value a screen or area holds for the row.
    var value: ScopedBarValue {
        switch self {
        case .spaceBar: .spaceBarShow
        case .appBar(let mode): .appBarShow(mode)
        }
    }

    /// Whether the row is a layout's App Bar's.
    var isAppBar: Bool { bar == .app }
}

/// A bar's Show for a picked screen or area (#3517 ruling 30,
/// #3612, #3618): an area's own visibility, keyed by its Screen N,
/// `N` or `N#id` (#3647 ▸ lane 3c).
extension SettingsModel {
    /// What `key` shows for `row`: the Space Bar's own value, else
    /// the bar's; a layout's App Bar entry, nil for Inherit, which
    /// follows that layout's own Show.
    func screenShow(_ row: BarShowRow, on key: String) -> ShelfVisibility? {
        let settings = config.settings
        switch row {
        case .spaceBar:
            return settings.spaceBarStyle.visibilityOverride[key]
                ?? settings.spaceBarStyle.visibility
        case .appBar(let mode):
            return TilingSettings.appBarPath(for: mode).flatMap {
                settings[keyPath: $0].visibilityOverride[key]
            }
        }
    }

    /// The picked area's Show binding: the Space Bar's own value
    /// stores nothing for the area; a layout's App Bar's nil,
    /// Inherit, clears that layout's entry. Reached only under a
    /// picked area (`activeBarsScope`).
    func screenShowBinding(
        _ row: BarShowRow,
        on key: String
    ) -> Binding<ShelfVisibility?> {
        Binding(
            get: { self.screenShow(row, on: key) },
            set: { value in
                var next = self.config.settings
                switch row {
                case .spaceBar:
                    guard let value else { return }
                    next.spaceBarStyle.setVisibility(value, on: key)
                case .appBar(let mode):
                    guard let path = TilingSettings.appBarPath(for: mode)
                    else { return }
                    next[keyPath: path].setVisibility(value, on: key)
                }
                guard next != self.config.settings else { return }
                self.config.settings = next
            }
        )
    }

    /// A bar's own Show row — the Space Bar's, or a layout's App
    /// Bar's — whose pick clears that bar's per-screen and per-area
    /// values through Core's doors (#3517 ruling 32), as a bar's
    /// edge pick clears its screens' edges.
    func barShowBinding(_ row: BarShowRow) -> Binding<ShelfVisibility> {
        Binding(
            get: {
                switch row {
                case .spaceBar:
                    self.config.settings.spaceBarStyle.visibility
                case .appBar(let mode):
                    TilingSettings.appBarPath(for: mode).map {
                        self.config.settings[keyPath: $0].visibility
                    } ?? .always
                }
            },
            set: { value in
                var next = self.config.settings
                switch row {
                case .spaceBar: next.spaceBarStyle.setVisibility(value)
                case .appBar(let mode):
                    next.setAppBarVisibility(value, in: mode)
                }
                guard next != self.config.settings else { return }
                self.config.settings = next
            }
        )
    }

    /// The screens and areas `bar` gives a visibility of their own:
    /// the Space Bar's, or any hosting layout's App Bar's.
    func screenShowKeys(_ bar: ScreenShowBar) -> Set<String> {
        let settings = config.settings
        let keys: Set<String>
        switch bar {
        case .space:
            keys = Set(settings.spaceBarStyle.visibilityOverride.keys)
        case .app:
            keys = Set(
                settings.appBarHosts.flatMap(\.visibilityOverride.keys)
            )
        }
        // Another count's values are that count's (#3644).
        return keys.filter { screenOrder.holds(raw: $0) }
    }

    /// A bar Show row's `?` while some screen or area shows that
    /// row its own way, which a pick there clears; another setup's
    /// are only named, since the picker lists none (#3644).
    func screenShowsHelp(_ row: BarShowRow) -> String? {
        let settings = config.settings
        let own: [String]
        switch row {
        case .spaceBar:
            own = Array(settings.spaceBarStyle.visibilityOverride.keys)
        case .appBar(let mode):
            own =
                settings.appBarHost(for: mode)
                .map { Array($0.appBar.visibilityOverride.keys) } ?? []
        }
        guard !own.isEmpty else { return nil }
        return own.contains { screenOrder.holds(raw: $0) }
            ? BarsGateHelp.screenShowsDiffer
            : BarsGateHelp.otherSetupDiffers
    }

    /// The Show menu's choices for `row`: a layout's App Bar takes
    /// Inherit, which stores nothing, ahead of its three values.
    static func screenShowOptions(
        _ row: BarShowRow
    ) -> [(ShelfVisibility?, String)] {
        let values = AppBarOptions.visibility.map {
            (Optional($0.0), $0.1)
        }
        guard row.isAppBar else { return values }
        return [(nil, inheritShow)] + values
    }

    /// A screen's or area's name in the Screen or area picker
    /// (#3612): as Settings ▸ Screens says it (`areaName(_:on:)`)
    /// where a connected screen holds its number, else as the diff
    /// words a Screen N key (`SettingsValueReadout.screenWords`).
    func perScreenName(key: String) -> String {
        guard let slot = ScreenSlotKey(parsing: key) else { return key }
        let number = slot.screen
        let split =
            areaKeys(ofNumber: slot.number).count > 1
            || slot.areaID != 0
        let display = screenOrder.runtimeKey(of: number).flatMap { held in
            displays.first { $0.fingerprint == held.fingerprint }
        }
        if let display, !split || areaLabel(slot.areaID, on: display) != nil {
            return areaName(split ? slot.areaID : nil, on: display)
        }
        return SettingsValueReadout.screenWords(
            slot,
            screenOrder,
            config.settings.displayAreas
        )
    }

    /// A screen's or area's name where no one connected screen words
    /// it, and its diff row's: `screen`, and on a split screen
    /// `area`, else the area's stored name, else its position in the
    /// stored split (`ScreenSplit.positions`), else its number in
    /// reading order.
    static func perScreenName(
        screen: String,
        key: String,
        splits: [String: ScreenSplit],
        area label: String? = nil
    ) -> String {
        let area = ScreenAreaKey(parsing: key)
        let keys = ScreenSplit.areaKeys(of: area.fingerprint, in: splits)
        guard keys.count > 1 || area.areaID != 0 else { return screen }
        let split = splits[area.fingerprint]
        let stored = split?.areas.first { $0.id == area.areaID }?.name
        let position = split?.positions[area.areaID].map {
            ScreenAreaWords.position($0)
        }
        let place = keys.firstIndex(of: key) ?? area.areaID
        return ScreenAreaWords.composed(
            screen: screen,
            area: label ?? stored ?? position
                ?? ScreenAreaWords.position(.numbered(place + 1))
        )
    }

    /// A layout's App Bar choice with no value of its own: the
    /// layout's Show under All screens (#3618).
    static var inheritShow: String {
        L("kiwishelf.show.screen.app_bar.inherit", "Inherit")
    }
}

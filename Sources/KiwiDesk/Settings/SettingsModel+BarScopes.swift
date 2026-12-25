import KiwiDeskCore
import SwiftUI

/// One value a screen or area can hold of its own (#4152 ▸ lane 6):
/// a bar's Show, a layout's App Bar Show, or an edge. "Own" is a
/// stored entry, never a comparison of values.
enum ScopedBarValue: Hashable {
    case spaceBarShow
    case appBarShow(LayoutMode)
    case spaceBarEdge
    case appBarEdge
    case pocketEdge

    /// The block its row stands in.
    var block: ShelfBlock {
        switch self {
        case .spaceBarShow, .spaceBarEdge: .spaceBar
        case .appBarShow, .appBarEdge: .appBar
        case .pocketEdge: .pocket
        }
    }

    /// Every value, the App Bar's Show once per hosting layout
    /// (`FollowStatusTests` holds them to the census).
    static var all: [ScopedBarValue] {
        [.spaceBarShow, .spaceBarEdge]
            + LayoutMode.allCases
            .filter { TilingSettings.appBarPath(for: $0) != nil }
            .map(ScopedBarValue.appBarShow)
            + [.appBarEdge, .pocketEdge]
    }
}

extension SettingsModel {
    /// The screen or area Each bar and Pocket edits, nil for All
    /// screens — also while the pick has left the list.
    var activeBarsScope: String? {
        guard let scope = nav.barsScope, offersScreenScopes,
            screenScopes.contains(where: { $0.id == scope })
        else { return nil }
        return scope
    }

    /// Whether `key`, a screen or area, holds `value` as its own.
    func hasOwn(_ value: ScopedBarValue, on key: String) -> Bool {
        let settings = config.settings
        switch value {
        case .spaceBarShow:
            return settings.spaceBarStyle.visibilityOverride[key] != nil
        case .appBarShow(let mode):
            return TilingSettings.appBarPath(for: mode).map {
                settings[keyPath: $0].visibilityOverride[key] != nil
            } ?? false
        case .spaceBarEdge:
            return settings.spaceBarStyle.edgeOverride[key] != nil
        case .appBarEdge:
            return settings.appBarStyle.edgeOverride[key] != nil
        case .pocketEdge:
            return settings.kiwishelf.pocketEdges.edgeOverride[key] != nil
        }
    }

    /// Drops `key`'s own `value`, so it follows All screens again;
    /// no other entry moves.
    func clearOwn(_ value: ScopedBarValue, on key: String) {
        var next = config.settings
        switch value {
        case .spaceBarShow:
            next.spaceBarStyle.setVisibility(
                next.spaceBarStyle.visibility,
                on: key
            )
        case .appBarShow(let mode):
            guard let path = TilingSettings.appBarPath(for: mode)
            else { return }
            next[keyPath: path].setVisibility(nil, on: key)
        case .spaceBarEdge:
            next.spaceBarStyle.clearEdge(on: key)
        case .appBarEdge:
            next.appBarStyle.clearEdge(on: key)
        case .pocketEdge:
            next.kiwishelf.pocketEdges.clearEdge(on: key)
        }
        storeScoped(next)
    }

    /// Every write of a picked screen's or area's value. One that
    /// drops the last entry listing the pick keeps it
    /// (`SettingsNavigation.barsScopeKept`).
    func storeScoped(_ next: TilingSettings) {
        guard next != config.settings else { return }
        let scope = activeBarsScope
        config.settings = next
        if scope != nil, activeBarsScope == nil { nav.barsScopeKept = true }
    }
}

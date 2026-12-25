import Foundation
import KiwiDeskCore
import SwiftUI

/// KiwiHub's sides (#2229, #2246, #2265, #2309, #1229): the window
/// switcher's list, the shortcuts sheet and the view picker's
/// lines in the order of their keys J K L, then the Desktop
/// overview and the clipboard history (#4167), one field above all
/// of them. ⇥ steps forward and ⇧⇥ back, wrapping, and each side's
/// own shortcut reaches it while the panel is up. One enum with
/// Core's, so the panel and `kiwihub.show` cannot map a side two
/// ways.
typealias JumpScope = KiwiHubSide

extension KiwiHubSide {
    /// The side ⇥ (forward) or ⇧⇥ reaches among `sides`, wrapping;
    /// from a side turned off, the first (#4166).
    func stepped(forward: Bool, in sides: [JumpScope]) -> JumpScope {
        guard let index = sides.firstIndex(of: self) else {
            return sides.first ?? self
        }
        let offset = forward ? 1 : sides.count - 1
        return sides[(index + offset) % sides.count]
    }

    /// The scope switch's VoiceOver name.
    @MainActor static var switchName: String {
        L("jump.scope.label", "Show")
    }

    /// The switch segment's tooltip and VoiceOver name, and the
    /// footer's ⇥ hint.
    @MainActor var title: String {
        switch self {
        case .windows: return L("jump.scope.windows", "Windows")
        case .shortcuts:
            return L("jump.scope.shortcuts", "Shortcuts")
        case .view: return L("jump.scope.view", "View")
        case .desktops: return L("jump.scope.desktops", "Desktops")
        case .clipboard: return L("jump.scope.clipboard", "Clipboard")
        }
    }

    /// The whole panel's VoiceOver name, the product name around
    /// every side's (#2265).
    @MainActor static var panelName: String {
        L("kiwihub.name", "KiwiHub")
    }

    /// The side's VoiceOver name, and the noun its shortcut row
    /// shows (#2245, `ShortcutsPanelNounTests`).
    @MainActor var panelName: String {
        switch self {
        case .windows: return L("jump.panel.ax_label", "Window switcher")
        case .shortcuts:
            return L("shortcuts.panel.ax_label", "Shortcuts panel")
        case .view:
            return L("view_picker.panel.ax_label", "View picker")
        case .desktops:
            return L("desktop_overview.panel.ax_label", "Desktop overview")
        case .clipboard:
            return L("clipboard.panel.ax_label", "Clipboard history")
        }
    }

    /// The field's placeholder and its VoiceOver name.
    @MainActor var fieldName: String {
        switch self {
        case .windows: return L("jump.field.label", "Jump to window")
        case .shortcuts:
            return L("shortcuts.field.label", "Search shortcuts")
        case .view:
            return L(
                "view_picker.field.label",
                "Search layouts, profiles and lenses"
            )
        case .desktops:
            return L("desktop_overview.field.label", "Search windows")
        case .clipboard:
            return L("clipboard.field.label", "Search clipboard")
        }
    }
}

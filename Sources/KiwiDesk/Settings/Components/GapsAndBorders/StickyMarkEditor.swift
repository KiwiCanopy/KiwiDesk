import KiwiDeskCore
import SwiftUI

/// Sticky window mark settings editor (#414), with the floating
/// mark's switch beside it (#1799). Deliberately ungated on the
/// Space Bar — the marks survive the bar going off;
/// `StickyMarkUngatedTests` keeps them ungated.
struct StickyMarkEditor: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        SettingsSection(
            SettingsCatalog.gapsAndBorders.stickyWindows
        ) {
            CrossReferenceRow(
                prose: Self.shortcutsProse,
                linkTitle: SettingsDestination.shortcuts.title,
                destination: .shortcuts
            )
            ToggleRow(
                label: L(
                    "sticky.mark",
                    "Show mark on sticky windows"
                ),
                isOn: $model.config.settings.stickyStyle.mark,
                help: Self.markHelp
            )
            ToggleRow(
                label: L(
                    "floating.mark",
                    "Show mark on floating windows"
                ),
                isOn: $model.config.settings.floatingStyle.mark,
                help: Self.floatingMarkHelp
            )
        }
    }

    static var shortcutsProse: String {
        L(
            "sticky.caption",
            "Sticky windows stay visible on every "
                + "Space (%1$@, in %2$@).",
            L("keybinding.toggle_sticky", "Toggle sticky everywhere"),
            CrossReferenceRow.linkSlot
        )
    }

    private static var floatingMarkHelp: String {
        L(
            "floating.mark.help",
            "Draws a small mark in the top-right corner of a "
                + "floating window, including one in a Space "
                + "using the %1$@ layout. A window that floats "
                + "only because of its Space's layout gets no "
                + "mark.",
            L("layout.floating.name", "Floating")
        )
    }

    /// Hoisted out of `body` for the type-checker: a
    /// `+`-concatenated literal inside a `ViewBuilder` is the
    /// shape that compiles here and dies on the slower CI runner
    /// (gui-swiftui.md).
    private static var markHelp: String {
        L(
            "sticky.mark.help",
            "A sticky window can look identical to a normal "
                + "one, so KiwiDesk draws a small mark in its "
                + "top-right corner. The mark is also how a "
                + "refused move explains itself, whether you "
                + "dragged the window or used a shortcut, so "
                + "turning the mark off silences those messages "
                + "too. The Space Bar shows its own sticky badge "
                + "either way; hide the bar as well and no "
                + "sticky signal is left."
        )
    }
}

import KiwiDeskCore

/// The layout cycle's rows through the `mode_cycle` list (#453)
/// and KiwiHub's view picker (#762, #2265, #2309). Written out per row
/// so each key stays a literal `scripts/extract-keys` can see.
extension KeybindingCatalog {
    static let nextLayout = NavCommand(
        label: "Next layout",
        lua: "KiwiDesk.cycle_mode()",
        displayLabel: {
            L("keybinding.next_layout", "Switch to next layout")
        }
    )

    static let previousLayout = NavCommand(
        label: "Previous layout",
        lua: "KiwiDesk.cycle_mode(\"prev\")",
        displayLabel: {
            L("keybinding.previous_layout", "Switch to previous layout")
        }
    )

    /// The view picker, KiwiHub's View side (#2229, #2265, #2309).
    static let showLayoutPicker = NavCommand(
        label: "Show view picker",
        lua: KiwiHubSide.view.lua,
        displayLabel: {
            L("keybinding.show_view_picker", "Show view picker")
        }
    )

    /// The Desktop overview, KiwiHub's Desktops side (#1229),
    /// seeded on ⌃⌥O (#3167).
    static let showDesktopOverview = NavCommand(
        label: "Show Desktop overview",
        lua: KiwiHubSide.desktops.lua,
        displayLabel: {
            L("keybinding.show_desktop_overview", "Show Desktop overview")
        }
    )

    /// The clipboard history, KiwiHub's Clipboard side (#4167). No
    /// Settings row lists it until `KiwiHubSide.allCases` has the
    /// side.
    static let showClipboardHistory = NavCommand(
        label: "Show clipboard history",
        lua: KiwiHubSide.clipboard.lua,
        displayLabel: {
            L("keybinding.show_clipboard_history", "Show clipboard history")
        }
    )

    /// The layout cycle's rows (#453).
    static let layoutCycleRows: [NavCommand] = [
        nextLayout,
        previousLayout,
    ]

    /// Every Layout group row, one copy for every reader.
    static var layoutRows: [NavCommand] { layoutCycleRows }
}

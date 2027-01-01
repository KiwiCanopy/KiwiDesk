import AppKit
import KiwiDeskCore

/// Catalog backing shortcuts settings tab: navigation presets and application
/// launchers.
enum KeybindingCatalog {
    private static let directions = [
        ("left", "to the left"), ("down", "below"),
        ("up", "above"), ("right", "to the right"),
    ]

    /// The compass arguments, in the order the focus and swap sets
    /// list them.
    static let directionNames = directions.map(\.0)

    /// Translates direction argument for display (`docs/translating.md`).
    @MainActor private static func directionPhrase(
        _ dir: String
    ) -> String {
        switch dir {
        case "left":
            return L("keybinding.dir.left", "to the left")
        case "down":
            return L("keybinding.dir.below", "below")
        case "up":
            return L("keybinding.dir.above", "above")
        case "right":
            return L("keybinding.dir.right", "to the right")
        default:
            return dir
        }
    }

    /// Four directional focus rows (#68 §3.6.1).
    static let focusDirections: [NavCommand] = directions.map {
        dir,
        phrase in
        NavCommand(
            label: "Focus window \(phrase)",
            lua: "KiwiDesk.focus(\"\(dir)\")",
            displayLabel: {
                L(
                    "keybinding.focus_dir",
                    "Focus window %1$@",
                    directionPhrase(dir)
                )
            }
        )
    }

    /// "Go to Space …" commands for configured spaces.
    static func goToSpace(
        _ spaces: [SpaceID],
        icons: [SpaceID: String] = [:]
    ) -> [NavCommand] {
        spaces.map { space in
            NavCommand(
                label: SpaceLuaArg.label(.focus, space),
                lua: "KiwiDesk.focus_space"
                    + "(\(spaceArg(space)))",
                icon: icons[space],
                displayLabel: {
                    L(
                        "keybinding.go_to_space",
                        "Go to Space %1$@",
                        space.raw
                    )
                }
            )
        }
    }

    /// Four directional swap rows.
    static let swapDirections: [NavCommand] = directions.map {
        dir,
        phrase in
        NavCommand(
            label: "Swap with window \(phrase)",
            lua: "KiwiDesk.swap(\"\(dir)\")",
            displayLabel: {
                L(
                    "keybinding.swap_dir",
                    "Swap with window %1$@",
                    directionPhrase(dir)
                )
            }
        )
    }

    /// Interleaved "Move to Space" and "Move to Space & follow" command pairs
    /// (#678 Phase 3, #4).
    static func moveToSpace(
        _ spaces: [SpaceID],
        icons: [SpaceID: String] = [:]
    ) -> [NavCommand] {
        zip(
            moveToSpaceRows(spaces, icons: icons),
            moveToSpaceFollowRows(spaces, icons: icons)
        )
        .flatMap { [$0, $1] }
    }

    /// "Move to Space …" commands for configured spaces.
    static func moveToSpaceRows(
        _ spaces: [SpaceID],
        icons: [SpaceID: String] = [:]
    ) -> [NavCommand] {
        spaces.map { space in
            NavCommand(
                label: SpaceLuaArg.label(.move, space),
                lua:
                    "KiwiDesk.move_to_space(\(spaceArg(space)))",
                icon: icons[space],
                displayLabel: {
                    L(
                        "keybinding.move_to_space",
                        "Move to Space %1$@",
                        space.raw
                    )
                }
            )
        }
    }

    /// "Move to Space … & follow" commands for configured spaces.
    static func moveToSpaceFollowRows(
        _ spaces: [SpaceID],
        icons: [SpaceID: String] = [:]
    ) -> [NavCommand] {
        spaces.map { space in
            NavCommand(
                label: SpaceLuaArg.label(.moveAndFollow, space),
                lua: "KiwiDesk."
                    + "move_to_space_and_follow"
                    + "(\(spaceArg(space)))",
                icon: icons[space],
                displayLabel: {
                    L(
                        "keybinding.move_to_space_follow",
                        "Move to Space %1$@ & follow",
                        space.raw
                    )
                }
            )
        }
    }

    /// Grouped navigation commands for keybinding import classifier (#4, #58).
    static func navigationGroups(
        spaces: [SpaceID]
    ) -> [NavGroup] {
        [
            NavGroup(title: "KiwiHub", commands: kiwiHubRows),
            NavGroup(
                title: "Focus",
                commands: focusDirections + [screenLastRow]
                    + spaceStepRows + [newSpaceRow, temporarySpaceRow]
                    + lineupStepRows + [newLineup()]
                    + spaceHistoryRows + [spaceLastRow]
                    + goToSpace(spaces)
            ),
            NavGroup(title: "KiwiVision", commands: [toggleKiwiVision]),
            NavGroup(
                title: "KiwiShelf",
                commands: [toggleSpaceBar, toggleAppBar]
            ),
            NavGroup(
                title: "Window Management",
                commands: swapDirections
                    + screenMoveRows
                    + trackRows
                    + moveToSpace(spaces)
                    + moveToSpaceLineupRows(spaces)
            ),
            NavGroup(title: "Layout", commands: layoutRows),
        ]
    }

    /// Formats space ID as quoted Lua string argument (#13).
    static func spaceArg(_ space: SpaceID) -> String {
        quote(space.raw)
    }

    /// Quotes raw string via `SpaceLuaArg.quote`.
    static func quote(_ raw: String) -> String {
        SpaceLuaArg.quote(raw)
    }

    /// KiwiHub's sides in the order of their keys, J K L (#2265),
    /// the switcher's last-app opener beside its own (#3135), then
    /// the Spaces side (#1229) and the clipboard history (#4167).
    static var kiwiHubRows: [NavCommand] {
        [
            jumpToWindow, jumpToLastApp, showShortcuts, showLayoutPicker,
            showDesktopOverview, showClipboardHistory,
        ]
    }

    /// The window switcher (#1875): "Show" and the side's
    /// VoiceOver name (#2245). The stored label stays the identity
    /// a binding is matched by.
    static let jumpToWindow = NavCommand(
        label: "Jump to window",
        lua: KiwiHubSide.windows.lua,
        displayLabel: {
            L("keybinding.show_window_switcher", "Show window switcher")
        }
    )

    /// The row that opens `side`.
    static func opener(of side: KiwiHubSide) -> NavCommand {
        switch side {
        case .windows: jumpToWindow
        case .shortcuts: showShortcuts
        case .view: showLayoutPicker
        case .spaces: showDesktopOverview
        case .clipboard: showClipboardHistory
        }
    }

    /// The Lua of every key that opens KiwiHub — each side's and the
    /// switcher's last-app opener (#3135) — which the Shortcuts side
    /// leaves out (#2246).
    static var kiwiHubOpenerLuas: Set<String> {
        Set(JumpScope.allCases.map(\.lua) + [jumpToLastApp.lua])
    }

    /// The window switcher with its app strip on the app of the
    /// window used last (#3135), named for the strip it lands on
    /// (#4097). The stored label stays the identity a binding is
    /// matched by.
    static let jumpToLastApp = NavCommand(
        label: "Show window switcher for last app",
        lua: KiwiHubSide.lastAppLua,
        displayLabel: {
            L(
                "keybinding.show_window_switcher_last_app",
                "Show recent apps"
            )
        }
    )

    /// KiwiVision on or off (#2103).
    static let toggleKiwiVision = NavCommand(
        label: "Toggle KiwiVision",
        lua: "kiwivision.toggle()",
        displayLabel: {
            L("keybinding.toggle_kiwivision", "Toggle KiwiVision")
        }
    )

    /// The Space Bar's show/hide shortcut (#761).
    static let toggleSpaceBar = NavCommand(
        label: "Show or hide the Space Bar",
        lua: "space_bar.toggle_reveal()",
        displayLabel: {
            L("keybinding.toggle_space_bar", "Show or hide the Space Bar")
        }
    )

    /// The App Bar's show/hide shortcut (#761).
    static let toggleAppBar = NavCommand(
        label: "Show or hide the App Bar",
        lua: "app_bar.toggle_reveal()",
        displayLabel: {
            L("keybinding.toggle_app_bar", "Show or hide the App Bar")
        }
    )

    /// Command opening shortcuts cheat sheet overlay (#330, #602).
    static let showShortcuts = NavCommand(
        label: "Show shortcuts panel",
        lua: ShortcutsOpenBinding.lua,
        displayLabel: {
            L("keybinding.show_shortcuts", "Show shortcuts panel")
        }
    )

    /// Command opening settings window (`OpenSettingsClassifyTests`, #678 item
    /// 18).
    static let openSettings = NavCommand(
        label: "Open Settings",
        lua: "KiwiDesk.open_settings()",
        displayLabel: {
            L("keybinding.open_settings", "Open Settings")
        }
    )

    /// The look picker (#3038), KiwiDesk's own surface beside
    /// Settings, never a KiwiHub side.
    static let showLookPicker = NavCommand(
        label: "Show look picker",
        lua: ShelfLook.pickerLua,
        displayLabel: {
            L("keybinding.show_look_picker", "Show look picker")
        }
    )

    /// The Space overview (#4528), likewise no KiwiHub side.
    static let showSpaceOverview = NavCommand(
        label: "Show Space overview",
        lua: KiwiCore.spaceOverviewLua,
        displayLabel: {
            L("keybinding.show_space_overview", "Show Space overview")
        }
    )
}

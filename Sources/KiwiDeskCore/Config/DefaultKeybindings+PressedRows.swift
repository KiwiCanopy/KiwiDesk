import Foundation

/// The seed's pressed `⌃⌥` panel, layout, KiwiVision, sizing and
/// maximize rows (#453, #762, #1875, #2103, #2303, #2448), each its
/// own builder so the generations name it.
extension DefaultKeybindings {
    /// Next layout on `⌃⌥C` (#453).
    public static func nextLayoutRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+c",
            lua: "KiwiDesk.cycle_mode()",
            kind: .navigation,
            label: "Next layout"
        )
    }

    /// The layout picker on `⌃⌥L` (#762), L for layout.
    public static func layoutPickerRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+l",
            lua: KiwiHubSide.view.lua,
            kind: .navigation,
            label: "Show view picker"
        )
    }

    /// The window switcher on `⌃⌥J` (#1875), J for jump.
    public static func jumpToWindowRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+j",
            lua: KiwiHubSide.windows.lua,
            kind: .navigation,
            label: "Jump to window"
        )
    }

    /// The window switcher on its last app on `⌥⇥` (#3135, owner
    /// 2026-11-09): off the `⌃⌥` ladder by ruling, so no base moves
    /// it.
    public static func windowSwitcherLastAppRow() -> KeyBinding {
        KeyBinding(
            combo: "option+tab",
            lua: KiwiHubSide.lastAppLua,
            kind: .navigation,
            label: "Show window switcher for last app"
        )
    }

    /// The Spaces side on `⌃⌥O` (#3167), O for overview, its name
    /// until #4527: a plain chord, so a default install runs no
    /// keyboard tap (#2601). Free in `SystemShortcuts.map` and
    /// macOS's symbolic hotkeys (read 2026-11-10). The label is a
    /// stored identifier nothing shows, kept over #4527's rename.
    public static func desktopOverviewRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+o",
            lua: KiwiHubSide.spaces.lua,
            kind: .navigation,
            label: "Show Desktop overview"
        )
    }

    /// The Space overview on `⌃⌥⌘↑` (#4528), the arrow left over on
    /// the tier that steps the Spaces. Free in `SystemShortcuts.map`.
    public static func spaceOverviewRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+command+up",
            lua: KiwiCore.spaceOverviewLua,
            kind: .navigation,
            label: "Show Space overview"
        )
    }

    /// The clipboard history on `⌃⌥B` (#4167), B for clipboard. macOS
    /// and other apps keep the chord while the history is off
    /// (`KiwiHubDoors`). Free in `SystemShortcuts.map` and macOS's
    /// symbolic hotkeys (read 2026-12-26).
    public static func clipboardHistoryRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+b",
            lua: KiwiHubSide.clipboard.lua,
            kind: .navigation,
            label: "Show clipboard history"
        )
    }

    /// Through the temporary Spaces on `⌃⌥0` (#4530), the digit left
    /// for the Spaces without one of their own.
    public static func temporarySpaceRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+0",
            lua: "KiwiDesk.focus_space_temporary()",
            kind: .navigation,
            label: "Go to temporary Space"
        )
    }

    /// KiwiVision on `⌃⌥V` (#2103), V for vision. Free in
    /// `SystemShortcuts.map` and macOS's symbolic hotkeys
    /// (read 2026-10-14).
    public static func kiwiVisionRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+v",
            lua: "kiwivision.toggle()",
            kind: .navigation,
            label: "Toggle KiwiVision"
        )
    }

    /// The look picker on `⌃⌥⇧L` (#3038), L for look. Free in
    /// `SystemShortcuts.map`, macOS's symbolic hotkeys and the
    /// menus of every running app (read 2026-11-26).
    public static func lookPickerRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+shift+l",
            lua: ShelfLook.pickerLua,
            kind: .navigation,
            label: "Show look picker"
        )
    }

    /// Reset sizes in this Space on `⌃⌥R` (#2303), R for reset:
    /// `reset_layout_sizing` on the active Space. Free in
    /// `SystemShortcuts.map`, macOS's symbolic hotkeys and every
    /// running app's menus (read 2026-10-18).
    public static func resetSizesRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+r",
            lua: "KiwiDesk.reset_layout_sizing()",
            kind: .navigation,
            label: "Reset sizes in this Space"
        )
    }

    /// Undo and redo the arrangement on `⌃⌥Z` and `⌃⌥⇧Z` (#3515),
    /// Z as ⌘Z; `⇧` reverses its twin as ⌘⇧Z does. `key` is the
    /// `KeyCombo` name of the key that types "z" here, by letter
    /// rather than position (#3599, `layoutUndoKey`), else `z`
    /// where the seed holds it (`freeUndoKey`). `z` and QWERTZ's `y`
    /// are free in `SystemShortcuts.map` and the seed (read
    /// 2026-11-24); another layout's key is checked against the
    /// seed alone.
    public static func layoutUndoRows(key: String) -> [KeyBinding] {
        [
            KeyBinding(
                combo: "control+option+\(key)",
                lua: "KiwiDesk.undo_layout()",
                kind: .navigation,
                label: "Undo layout change"
            ),
            KeyBinding(
                combo: "control+option+shift+\(key)",
                lua: "KiwiDesk.redo_layout()",
                kind: .navigation,
                label: "Redo layout change"
            ),
        ]
    }

    /// The `KeyCombo` name of the key `keyCodeTyping` says types
    /// "z" (#3599), else `z`, the US position: a letter mnemonic,
    /// unlike the positional HJKL-style rows.
    public static func layoutUndoKey(
        keyCodeTyping: (String) -> UInt32?
    ) -> String {
        guard let code = keyCodeTyping("z"),
            let name = KeyCombo.keyName(for: code),
            KeyCombo.keyCodes[name] == code
        else { return "z" }
        return name
    }

    /// Maximize on `⌃⌥M` (#2448), M for maximize: the focused
    /// tiled window fills its screen. Free in the seed,
    /// `SystemShortcuts.map` and macOS's symbolic hotkeys
    /// (read 2026-10-21).
    public static func maximizeRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+m",
            lua: "KiwiDesk.toggle_maximized()",
            kind: .navigation,
            label: "Maximize"
        )
    }

    /// Tiling off and on for the Space on `⌃⌥T` (#3008), T for
    /// tiling (owner, 2026-11-08). Free in the seed,
    /// `SystemShortcuts.map` and macOS's symbolic hotkeys
    /// (read 2026-11-08).
    public static func toggleTilingRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+t",
            lua: "KiwiDesk.toggle_tiling()",
            kind: .navigation,
            label: "Tiling Off for This Space"
        )
    }

    /// Maximize Height on `⌃⌥⇧M` and Maximize Width on `⌃⌥⌘M`
    /// (#3062), related variants of Maximize's `⌃⌥M`: `⇧` the first,
    /// `⌘` the second (owner, 2026-11-07). Free in
    /// `SystemShortcuts.map`, `com.apple.symbolichotkeys` and the
    /// menus of every running app (read 2026-11-07).
    public static func directionalMaximizeRows() -> [KeyBinding] {
        [
            KeyBinding(
                combo: "control+option+shift+m",
                lua: "KiwiDesk.toggle_maximized(\"height\")",
                kind: .navigation,
                label: "Maximize Height"
            ),
            KeyBinding(
                combo: "control+option+command+m",
                lua: "KiwiDesk.toggle_maximized(\"width\")",
                kind: .navigation,
                label: "Maximize Width"
            ),
        ]
    }

    /// Pocket on `⌃⌥P` (#2446), P for pocket: the chord pin held
    /// until 3.3.0, which keeps no default (owner, 2026-10-20).
    public static func pocketRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+p",
            lua: "KiwiDesk.pocket()",
            kind: .navigation,
            label: "Pocket or take out"
        )
    }

    /// Toggle Pocket on `⌃⌥⇧P` (#2675), beside Pocket's
    /// `⌃⌥P`. Free in the seed and `SystemShortcuts.map` (read
    /// 2026-10-27).
    public static func pocketWindowRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+shift+p",
            lua: "KiwiDesk.toggle_pocket_window()",
            kind: .navigation,
            label: "Toggle Pocket"
        )
    }

    /// The Pocket's list on `⌃⌥⌘P` (#2974), the heavier press beside
    /// Pocket's `⌃⌥P`. Free in `com.apple.symbolichotkeys` and in the
    /// main menus of the installed apps that ship one (read
    /// 2026-11-07).
    public static func pocketListRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+command+p",
            lua: "pocket.toggle_list()",
            kind: .navigation,
            label: "Open or close the Pocket's list"
        )
    }

    /// The bars' shortcuts (#761): the Space Bar on `⌃⌥G`, the App
    /// Bar on `⌃⌥H` — the home row beside KiwiHub's J K L, the keys
    /// that show something (owner, 2026-10-19). Free in the seed and
    /// in `SystemShortcuts.map` (checked 2026-10-19).
    public static func barRevealRows() -> [KeyBinding] {
        [
            KeyBinding(
                combo: "control+option+g",
                lua: "space_bar.toggle_reveal()",
                kind: .navigation,
                label: "Show or hide the Space Bar"
            ),
            KeyBinding(
                combo: "control+option+h",
                lua: "app_bar.toggle_reveal()",
                kind: .navigation,
                label: "Show or hide the App Bar"
            ),
        ]
    }

    /// Previous layout on `⌃⌥⇧C`, `⇧` reversing its twin as on
    /// `Tab` (#453, widening #1655 to a letter).
    public static func previousLayoutRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+shift+c",
            lua: "KiwiDesk.cycle_mode(\"prev\")",
            kind: .navigation,
            label: "Previous layout"
        )
    }
}

import Foundation

/// First-run starter keyboard shortcuts (#91, #270, #1075, #1056,
/// #1655).
/// Parity guarded by `DefaultSeedCatalogParityTests`.
public enum DefaultKeybindings {
    private static let directions = [
        ("left", "to the left"),
        ("down", "below"),
        ("up", "above"),
        ("right", "to the right"),
    ]

    /// Starter keybindings for base `default` mode (#91, #466, #1094, #602),
    /// on `base` (#2460), undo on `undoKey` (#3599, `layoutUndoKey`).
    public static func bindings(
        spaces: [SpaceID],
        resizeStep: Int,
        base: ShortcutBase,
        undoKey: String = "z"
    ) -> [KeyBinding] {
        var rows: [KeyBinding] = []
        // Tier 1 — ⌃⌥: focus window / space
        for (dir, phrase) in directions {
            rows.append(
                KeyBinding(
                    combo: "control+option+\(dir)",
                    lua: "KiwiDesk.focus(\"\(dir)\")",
                    kind: .navigation,
                    label: "Focus window \(phrase)"
                )
            )
        }
        for (digit, space) in numbered(spaces) {
            rows.append(focusSpaceRow(digit: digit, space: space))
        }
        // Tier 2 — ⌃⌥⇧: act on the window — swap it, send it
        for (dir, phrase) in directions {
            rows.append(
                KeyBinding(
                    combo: "control+option+shift+\(dir)",
                    lua: "KiwiDesk.swap(\"\(dir)\")",
                    kind: .navigation,
                    label: "Swap with window \(phrase)"
                )
            )
        }
        for (digit, space) in numbered(spaces) {
            rows.append(moveSpaceRow(digit: digit, space: space))
        }
        // Tier 3 — ⌃⌥⌘: step the Spaces / move to space and follow
        rows.append(contentsOf: spaceStepRows())
        rows.append(temporarySpaceRow())
        for (digit, space) in numbered(spaces) {
            rows.append(followSpaceRow(digit: digit, space: space))
        }
        // History — ⌥⌘Tab, ⇧ reversing it as everywhere on macOS
        rows.append(contentsOf: spaceHistoryRows())
        // Size — ⌥⌘ (#1075)
        rows.append(contentsOf: resizeRows(step: resizeStep))
        // Toggles — ⌃⌥ (#1094)
        rows.append(
            KeyBinding(
                combo: "control+option+f",
                lua: "KiwiDesk.toggle_floating()",
                kind: .navigation,
                label: "Toggle floating"
            )
        )
        rows.append(
            KeyBinding(
                combo: "control+option+s",
                lua: "KiwiDesk.toggle_sticky()",
                kind: .navigation,
                label: "Toggle sticky"
            )
        )
        rows.append(pocketRow())
        rows.append(pocketWindowRow())
        rows.append(pocketListRow())
        rows.append(nextLayoutRow())
        rows.append(previousLayoutRow())
        rows.append(layoutPickerRow())
        rows.append(jumpToWindowRow())
        rows.append(windowSwitcherLastAppRow())
        rows.append(desktopOverviewRow())
        rows.append(spaceOverviewRow())
        rows.append(clipboardHistoryRow())
        rows.append(kiwiVisionRow())
        rows.append(lookPickerRow())
        rows.append(resetSizesRow())
        let undoAt = rows.count
        rows.append(maximizeRow())
        rows.append(contentsOf: directionalMaximizeRows())
        rows.append(toggleTilingRow())
        rows.append(contentsOf: barRevealRows())
        rows.append(contentsOf: appChromeRows())
        let undo = freeUndoKey(
            undoKey,
            among: rows.map(base.rebased),
            base: base
        )
        rows.insert(contentsOf: layoutUndoRows(key: undo), at: undoAt)
        return rows.map(base.rebased)
    }

    /// `key`, or the US `z` where a row of `rows` (on `base`)
    /// already holds one of the undo pair's chords on it (#3599):
    /// the one rule the seed and generation 15's top-up share.
    static func freeUndoKey(
        _ key: String,
        among rows: [KeyBinding],
        base: ShortcutBase
    ) -> String {
        let taken = Set(
            rows.compactMap { KeyCombo.parse($0.combo)?.registered }
        )
        let free = layoutUndoRows(key: key).allSatisfy {
            guard let combo = KeyCombo.parse(base.rebased($0).combo)
            else { return false }
            return !taken.contains(combo.registered)
        }
        return free ? key : "z"
    }

    /// The app-chrome rows on the `⌃⌥` base — ⌃⌥K opens the
    /// Shortcuts panel (#602), ⌃⌥, opens Settings (#1381) —
    /// seeded into the base layer here and into every
    /// GUI-created layer (`LayerChromeSeedTests`).
    public static func appChromeRows() -> [KeyBinding] {
        [showShortcutsRow(), openSettingsRow()]
    }

    public static func showShortcutsRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+k",
            lua: KiwiHubSide.shortcuts.lua,
            kind: .navigation,
            label: "Show shortcuts panel"
        )
    }

    public static func openSettingsRow() -> KeyBinding {
        KeyBinding(
            combo: "control+option+comma",
            lua: "KiwiDesk.open_settings()",
            kind: .navigation,
            label: "Open Settings"
        )
    }

    /// The previous and next Space in the screen's order (#1655),
    /// on the ⌃⌥⌘ + scroll step's base.
    public static func spaceStepRows() -> [KeyBinding] {
        [
            KeyBinding(
                combo: "control+option+command+left",
                lua: "KiwiDesk.focus_space_previous()",
                kind: .navigation,
                label: "Go to previous Space"
            ),
            KeyBinding(
                combo: "control+option+command+right",
                lua: "KiwiDesk.focus_space_next()",
                kind: .navigation,
                label: "Go to next Space"
            ),
        ]
    }

    /// Back and forward through the Space history (#1655).
    public static func spaceHistoryRows() -> [KeyBinding] {
        [
            KeyBinding(
                combo: "option+command+tab",
                lua: "KiwiDesk.focus_space_back()",
                kind: .navigation,
                label: "Go back in Space history"
            ),
            KeyBinding(
                combo: "shift+option+command+tab",
                lua: "KiwiDesk.focus_space_forward()",
                kind: .navigation,
                label: "Go forward in Space history"
            ),
        ]
    }

    static func focusSpaceRow(
        digit: String,
        space: SpaceID
    ) -> KeyBinding {
        KeyBinding(
            combo: "control+option+\(digit)",
            lua: "KiwiDesk.focus_space"
                + "(\(SpaceLuaArg.quote(space.raw)))",
            kind: .navigation,
            label: SpaceLuaArg.label(.focus, space)
        )
    }

    static func moveSpaceRow(
        digit: String,
        space: SpaceID
    ) -> KeyBinding {
        KeyBinding(
            combo: "control+option+shift+\(digit)",
            lua: "KiwiDesk.move_to_space"
                + "(\(SpaceLuaArg.quote(space.raw)))",
            kind: .navigation,
            label: SpaceLuaArg.label(.move, space)
        )
    }

    static func followSpaceRow(
        digit: String,
        space: SpaceID
    ) -> KeyBinding {
        KeyBinding(
            combo: "control+option+command+\(digit)",
            lua: "KiwiDesk.move_to_space_and_follow"
                + "(\(SpaceLuaArg.quote(space.raw)))",
            kind: .navigation,
            label: SpaceLuaArg.label(.moveAndFollow, space)
        )
    }
}

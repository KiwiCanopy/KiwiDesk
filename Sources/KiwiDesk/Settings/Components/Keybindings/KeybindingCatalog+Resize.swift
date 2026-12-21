import KiwiDeskCore

/// Window size and float preset commands (#56, #58).
extension KeybindingCatalog {
    /// Window-size and float presets for shortcuts view (#56, #58).
    static func resizeAndFloat(step: Int) -> [NavCommand] {
        ResizeRow.allCases.map { resizeRow($0, step: step) }
            + stepFreeCommands.filter {
                !offResizePage.contains($0.lua)
            }
    }

    /// The step-free commands `resizeAndFloat` leaves out (#4018).
    static let offResizePage = Set(
        [
            makeFloating, toggleDisplaySticky, makeSticky,
            makeDisplaySticky, makeUnsticky, openSettings, showLookPicker,
        ].map(\.lua)
    )

    /// Step-independent floating and sticky commands — THE one
    /// copy (review 2026-08-10): the import classifier's label map
    /// and the banner's roster both consume this list; as two
    /// hand-mirrors, a drifted command classified with an English
    /// label the banner interpolated untranslated.
    static let stepFreeCommands: [NavCommand] = [
        resetSizes,
        undoLayout,
        redoLayout,
        maximize,
        maximizeHeight,
        maximizeWidth,
        toggleFloating,
        toggleTiling,
        makeFloating,
        toggleSticky,
        toggleDisplaySticky,
        pocket,
        pocketWindow,
        pocketList,
        makeSticky,
        makeDisplaySticky,
        makeUnsticky,
        openSettings,
        showLookPicker,
    ]

    /// Resize row family identifiers (#678 Phase 3). Named, not
    /// positional: indexing into `resizeAndFloat` would silently
    /// re-point a family at its neighbour on any row insertion.
    enum ResizeRow: CaseIterable {
        case growWidth
        case shrinkWidth
        case growHeight
        case shrinkHeight
    }

    /// Constructs single-axis resize command (#4).
    static func resizeRow(
        _ row: ResizeRow,
        step: Int
    ) -> NavCommand {
        switch row {
        case .growWidth:
            return NavCommand(
                label: "Grow width",
                lua: "KiwiDesk.resize(\"x\", \(step))",
                displayLabel: {
                    L("keybinding.grow_width", "Grow width")
                }
            )
        case .shrinkWidth:
            return NavCommand(
                label: "Shrink width",
                lua: "KiwiDesk.resize(\"x\", -\(step))",
                displayLabel: {
                    L("keybinding.shrink_width", "Shrink width")
                }
            )
        case .growHeight:
            return NavCommand(
                label: "Grow height",
                lua: "KiwiDesk.resize(\"y\", \(step))",
                displayLabel: {
                    L("keybinding.grow_height", "Grow height")
                }
            )
        case .shrinkHeight:
            return NavCommand(
                label: "Shrink height",
                lua: "KiwiDesk.resize(\"y\", -\(step))",
                displayLabel: {
                    L(
                        "keybinding.shrink_height",
                        "Shrink height"
                    )
                }
            )
        }
    }

    /// `reset_layout_sizing` on the active Space (#764, #2303),
    /// the way back from the four resize rows above it.
    static let resetSizes = NavCommand(
        label: "Reset sizes in this Space",
        lua: "KiwiDesk.reset_layout_sizing()",
        displayLabel: {
            L("keybinding.reset_sizes", "Reset sizes in this Space")
        }
    )

    /// `toggle_maximized` (#2448): the focused tiled window fills
    /// its screen until pressed again.
    static let maximize = NavCommand(
        label: "Maximize",
        lua: "KiwiDesk.toggle_maximized()",
        displayLabel: { L("keybinding.maximize", "Maximize") },
        help: {
            L(
                "keybinding.maximize.help",
                "Fills the screen with this window and hides the "
                    + "bars, leaving the rest of the Space as it "
                    + "is. Press again, or move focus to another "
                    + "window, to put it back."
            )
        }
    )

    /// `toggle_maximized("height")` (#3062): the full height at
    /// the stored share or length of the width (#3460).
    static let maximizeHeight = NavCommand(
        label: "Maximize Height",
        lua: "KiwiDesk.toggle_maximized(\"height\")",
        displayLabel: {
            L("keybinding.maximize_height", "Maximize Height")
        },
        help: {
            L(
                "keybinding.maximize_height.help",
                "Fills the screen's height with this window, at a "
                    + "share of its width or a set width, leaving the "
                    + "rest of the "
                    + "Space as it is. Press again, or move focus to "
                    + "another window, to put it back."
            )
        }
    )

    /// `toggle_maximized("width")` (#3062): the full width at the
    /// stored share or length of the height (#3460).
    static let maximizeWidth = NavCommand(
        label: "Maximize Width",
        lua: "KiwiDesk.toggle_maximized(\"width\")",
        displayLabel: {
            L("keybinding.maximize_width", "Maximize Width")
        },
        help: {
            L(
                "keybinding.maximize_width.help",
                "Fills the screen's width with this window, at a "
                    + "share of its height or a set height, leaving the "
                    + "rest of the "
                    + "Space as it is. Press again, or move focus to "
                    + "another window, to put it back."
            )
        }
    )

    /// Toggle floating window command (#221).
    static let toggleFloating = NavCommand(
        label: "Toggle floating",
        lua: "KiwiDesk.toggle_floating()",
        displayLabel: {
            L("keybinding.toggle_floating", "Toggle floating")
        }
    )

    /// Toggle sticky across all spaces (#221, #414).
    static let toggleSticky = NavCommand(
        label: "Toggle sticky",
        lua: "KiwiDesk.toggle_sticky()",
        displayLabel: {
            L(
                "keybinding.toggle_sticky",
                "Toggle sticky everywhere"
            )
        },
        help: {
            L(
                "keybinding.toggle_sticky.help",
                "Keeps this window visible on every Space. A "
                    + "tiled sticky window can be rearranged only "
                    + "on its home Space — elsewhere, its position "
                    + "follows automatically. A floating sticky "
                    + "window isn't affected — it moves freely "
                    + "everywhere."
            )
        }
    )

    /// `pocket` (#2446): pockets the pocket window, takes it out
    /// and puts it back; with none marked, marks the focused one.
    static let pocket = NavCommand(
        label: "Pocket or take out",
        lua: "KiwiDesk.pocket()",
        displayLabel: {
            L("keybinding.pocket", "Pocket or take out")
        },
        help: {
            L(
                "keybinding.pocket.help",
                "Pockets your Pocket window from wherever you are, or "
                    + "takes it out as a float on the screen you're "
                    + "working on. With no Pocket window yet, it makes "
                    + "the focused window one and pockets it."
            )
        }
    )

    /// `toggle_pocket_window` (#2675): marks or unmarks the focused
    /// window as the pocket window.
    static let pocketWindow = NavCommand(
        label: "Toggle Pocket",
        lua: "KiwiDesk.toggle_pocket_window()",
        displayLabel: {
            L("keybinding.pocket_window", "Toggle Pocket")
        },
        help: {
            L(
                "keybinding.pocket_window.help",
                "Makes the focused window your Pocket window, or "
                    + "makes it an ordinary window again."
            )
        }
    )

    /// `pocket.toggle_list` (#2974): opens or closes the Pocket's
    /// list, wherever the Pocket is.
    static let pocketList = NavCommand(
        label: "Open or close the Pocket's list",
        lua: "pocket.toggle_list()",
        displayLabel: {
            L("keybinding.pocket_list", "Open or close the Pocket's list")
        },
        help: {
            L(
                "keybinding.pocket_list.help",
                "Opens the Pocket's list without moving a bar, to pick "
                    + "a window by keyboard: the arrow keys move the "
                    + "selection, Return takes the window out, Esc closes."
            )
        }
    )

    /// Toggle sticky on current display (#445): no Settings row
    /// since #2446 gave its chord to Pocket — bound through Lua,
    /// and kept here for the import classifier.
    static let toggleDisplaySticky = NavCommand(
        label: "Toggle display sticky",
        lua: "KiwiDesk.toggle_display_sticky()",
        displayLabel: {
            L(
                "keybinding.toggle_display_sticky",
                "Toggle sticky on this screen"
            )
        },
        help: {
            L(
                "keybinding.toggle_display_sticky.help",
                "Keeps this window visible on every Space of its "
                    + "home screen, the screen its own Space is on. "
                    + "Moving it to a Space on "
                    + "another screen re-homes it there. Turn a "
                    + "sticky window fully global with “%1$@”.",
                L(
                    "keybinding.toggle_sticky",
                    "Toggle sticky everywhere"
                )
            )
        }
    )

    /// Import classification anchor for make sticky (#4, #91).
    static let makeSticky = NavCommand(
        label: "Make sticky",
        lua: "KiwiDesk.make_sticky()",
        displayLabel: {
            L(
                "keybinding.make_sticky",
                "Make sticky everywhere"
            )
        }
    )

    static let makeDisplaySticky = NavCommand(
        label: "Make display sticky",
        lua: "KiwiDesk.make_display_sticky()",
        displayLabel: {
            L(
                "keybinding.make_display_sticky",
                "Make sticky on this screen"
            )
        }
    )

    static let makeUnsticky = NavCommand(
        label: "Make unsticky",
        lua: "KiwiDesk.make_unsticky()",
        displayLabel: {
            L("keybinding.make_unsticky", "Make unsticky")
        }
    )

    /// Import classification anchor for make floating (#4, #91, #221).
    static let makeFloating = NavCommand(
        label: "Make floating",
        lua: "KiwiDesk.make_floating()",
        displayLabel: {
            L("keybinding.make_floating", "Make floating")
        }
    )

    /// Parses single-axis resize magnitude and label from Lua
    /// (#56, #58). A SHAPE match, not byte-for-byte: a config
    /// whose step differs from the current one still lands in
    /// Size & float, and its magnitude reads back into
    /// `resize.step`.
    static func resizeShape(
        from lua: String
    ) -> (label: String, step: Int)? {
        let suffix = ")"
        let axes = [
            ("KiwiDesk.resize(\"x\", ", "width"),
            ("KiwiDesk.resize(\"y\", ", "height"),
        ]
        for (prefix, dimension) in axes {
            guard lua.hasPrefix(prefix), lua.hasSuffix(suffix)
            else { continue }
            let inner = lua.dropFirst(prefix.count)
                .dropLast(suffix.count)
            guard let value = Int(inner), value != 0 else {
                return nil
            }
            let verb = value < 0 ? "Shrink" : "Grow"
            return ("\(verb) \(dimension)", abs(value))
        }
        return nil
    }
}

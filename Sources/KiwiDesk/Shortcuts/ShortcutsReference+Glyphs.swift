import Foundation
import KiwiDeskCore

/// Shortcut reference row glyphs and combo string formatting
/// (`ShortcutsReferenceBuilder`, #820).
extension ShortcutsReferenceBuilder {
    /// A row's glyph: the command's own — a Space's or a layer's
    /// icon, symbol or emoji (#3267) — else its direction, its
    /// Space, or its verb. Every row the panel draws resolves to
    /// one (#2530, `ShortcutRowSymbolTests`).
    static func icon(for cmd: NavCommand) -> ShortcutGlyph? {
        ShortcutGlyph(icon: cmd.icon)
            ?? symbol(for: cmd).map(ShortcutGlyph.symbol)
    }

    /// The catalog's symbol for a row with no icon of its own.
    private static func symbol(for cmd: NavCommand) -> String? {
        directionIcons[cmd.lua]
            ?? spaceFallbackIcon(for: cmd.lua)
            ?? verbIcon(for: cmd.lua)
    }

    /// The focus and swap rows' glyphs, keyed on the catalog's own
    /// commands (#2529 ▸ Ruling): each wears its one direction, focus
    /// a line arrow, swap a filled triangle, so a one-sided line
    /// arrow always means a focus move.
    static let directionIcons: [String: String] = {
        let names = KeybindingCatalog.directionNames
        let focus = zip(KeybindingCatalog.focusDirections, names).map {
            ($0.lua, "arrow.\($1)")
        }
        let swap = zip(KeybindingCatalog.swapDirections, names).map {
            ($0.lua, "arrowtriangle.\($1).fill")
        }
        return Dictionary(uniqueKeysWithValues: focus + swap)
    }()

    /// The glyph a folded set wears in place of its first member's:
    /// every direction the set covers, never one (#2529 ▸ Ruling).
    /// Nil keeps the first member's, for sets whose members share
    /// one glyph or show both ways already.
    static func foldIcon(for family: ShortcutFold.Family) -> String? {
        switch family {
        case .goToSpace, .moveToSpace, .moveToSpaceFollow,
            .moveToSpaceLineup:
            return spaceGroupIcon
        case .focusDirections:
            return "arrow.up.and.down.and.arrow.left.and.right"
        case .swapDirections: return "arrow.triangle.swap"
        case .layoutCycle: return layoutCycle.drawn
        case .goToDesktop, .moveToDesktop, .moveToDesktopFollow,
            .spaceStep, .spaceHistory, .width, .height:
            return nil
        }
    }

    /// A symbol newer than the deployment floor, and the older one
    /// the floor's macOS draws instead (`ShortcutSymbolFloorTests`).
    struct FloorSymbol: Sendable {
        let name: String
        let floor: String
        /// The macOS `name` needs, the `#available` below.
        static let since = 15

        var drawn: String {
            if #available(macOS 15, *) { return name }
            return floor
        }
    }

    /// The layout cycle's arrows (#2529 ▸ Ruling).
    static let nextLayout = FloorSymbol(
        name: "arrow.trianglehead.clockwise",
        floor: "arrow.clockwise.circle"
    )
    static let previousLayout = FloorSymbol(
        name: "arrow.trianglehead.counterclockwise",
        floor: "arrow.counterclockwise.circle"
    )
    static let layoutCycle = FloorSymbol(
        name: "arrow.trianglehead.2.clockwise",
        floor: "arrow.triangle.2.circlepath"
    )
    static let floorSymbols = [nextLayout, previousLayout, layoutCycle]

    /// Numbered square icon fallback for Space switching commands.
    static func spaceFallbackIcon(
        for lua: String
    ) -> String? {
        guard lua.contains("_space"), lineupIcon(for: lua) == nil else {
            return nil
        }
        if let id = quotedArg(in: lua), let n = Int(id),
            (0...50).contains(n)
        {
            return "\(n).square"
        }
        return spaceGroupIcon
    }

    /// The Spaces glyph a row naming no one Space wears.
    static let spaceGroupIcon = ConceptSymbol.space

    /// A verb row's glyph on the key panel's Shortcuts side
    /// (#2246): the layout cycle, the size quartet and its reset
    /// (#2303), the float and
    /// sticky toggles — wearing the marks the windows wear — a
    /// layer switch, and the KiwiVision toggle wearing its Settings
    /// card's symbol (#2103). Read through `icon(for:)`, which the
    /// Settings rows draw from too (#2670).
    static func verbIcon(for lua: String) -> String? {
        // An Apple Shortcut's row, whatever it names (#3526).
        if AppleShortcutAction.name(from: lua) != nil {
            return AppleShortcutAction.symbol
        }
        switch lua {
        case "KiwiDesk.cycle_mode()":
            return nextLayout.drawn
        case "KiwiDesk.cycle_mode(\"prev\")":
            return previousLayout.drawn
        case "KiwiDesk.toggle_floating()":
            return FloatingStyle.symbolName
        case "KiwiDesk.toggle_sticky()":
            return StickyStyle.symbolName
        case "KiwiDesk.toggle_display_sticky()":
            return StickyStyle.displaySymbolName
        // The rows draw the pocket mark; this is its stand-in
        // where a surface draws symbols only (#2446, #2675).
        case "KiwiDesk.pocket()", "KiwiDesk.toggle_pocket_window()":
            return "tray.and.arrow.down.fill"
        // The pocket's list is a list (owner, 2026-11-08).
        case "pocket.toggle_list()":
            return "list.bullet"
        case "KiwiDesk.reset_layout_sizing()":
            return "arrow.counterclockwise"
        case "KiwiDesk.undo_layout()":
            return "arrow.uturn.backward"
        case "KiwiDesk.redo_layout()":
            return "arrow.uturn.forward"
        // KiwiHub's sides: the window switcher, the swap of two
        // windows (owner, 2026-10-27), and its last-app opener, which
        // opens the same side (#3135); the Shortcuts page's symbol;
        // View's "tune what you see"; the Desktops as a grid (#3284).
        // Every surface naming a side reads `sideSymbol(_:)`.
        case KiwiHubSide.windows.lua, KeybindingCatalog.jumpToLastApp.lua:
            return sideSymbol(.windows)
        case KiwiHubSide.shortcuts.lua:
            return sideSymbol(.shortcuts)
        case KiwiHubSide.view.lua:
            return sideSymbol(.view)
        case KiwiHubSide.spaces.lua:
            return sideSymbol(.spaces)
        case KiwiHubSide.clipboard.lua:
            return sideSymbol(.clipboard)
        // The panel draws KiwiDesk's own icon on this row; a
        // Settings row wears the Settings gear (#2670).
        case KeybindingCatalog.openSettings.lua:
            return "gearshape"
        // The look picker wears the Looks palette (#3038).
        case KeybindingCatalog.showLookPicker.lua:
            return "paintpalette"
        case KeybindingCatalog.showSpaceOverview.lua:
            return "rectangle.grid.1x2"
        // Back to the screen before (#2512), and a window sent there,
        // staying or following (#3117) — each its own glyph, the
        // next-screen step keeping `display.2` (#3284).
        case KeybindingCatalog.screenLastRow.lua:
            return ComposedSymbol.lastScreen.name
        case KeybindingCatalog.screenMoveRows[0].lua,
            KeybindingCatalog.screenMoveRows[1].lua:
            return "display.and.arrow.down"
        // The Space marker's hourglass, with a plus on the row that
        // always makes one (#4530).
        case KeybindingCatalog.newSpaceRow.lua:
            return "hourglass.badge.plus"
        case KeybindingCatalog.temporarySpaceRow.lua:
            return "hourglass"
        // Owner ruling on #2448.
        case "KiwiDesk.toggle_maximized()":
            return "arrow.up.left.and.arrow.down.right"
        // Its one-axis twins (#3062).
        case KeybindingCatalog.maximizeHeight.lua:
            return "arrow.up.and.down"
        case KeybindingCatalog.maximizeWidth.lua:
            return "arrow.left.and.right"
        // The Space Bar's tiling-off marker (#3008).
        case KeybindingCatalog.toggleTiling.lua:
            return StatusSpaceMark.tilingOffSymbol
        // The bars' show/hide (#2530): two arrowed strips, the Space
        // Bar's the 3.2.0 hiding-bars spotlight's and the App Bar's
        // its mirror at the screen's foot (#3284).
        case KeybindingCatalog.toggleSpaceBar.lua:
            return "menubar.arrow.up.rectangle"
        case KeybindingCatalog.toggleAppBar.lua:
            return "dock.arrow.down.rectangle"
        // Track's own verbs: to the line before or after (#2530); a
        // swap of two tracks wears the swap's triangle against the
        // track's line (owner, 2026-10-27).
        case KeybindingCatalog.moveToTrackRows[0].lua:
            return "arrow.backward.to.line"
        case KeybindingCatalog.moveToTrackRows[1].lua:
            return "arrow.forward.to.line"
        case KeybindingCatalog.trackSwapRows[0].lua:
            return "backward.end.fill"
        case KeybindingCatalog.trackSwapRows[1].lua:
            return "forward.end.fill"
        default:
            break
        }
        if let lineup = lineupIcon(for: lua) { return lineup }
        if lua.hasPrefix("KiwiDesk.switch_layer(") {
            return "square.3.layers.3d"
        }
        if lua.hasPrefix("kiwivision.toggle(") {
            return SettingsDestination.kiwiVision.symbol
        }
        guard lua.hasPrefix("KiwiDesk.resize(") else { return nil }
        let shrinks = lua.contains("-")
        if lua.contains("\"x\"") {
            return shrinks
                ? "arrow.right.and.line.vertical.and.arrow.left"
                : "arrow.left.and.line.vertical.and.arrow.right"
        }
        if lua.contains("\"y\"") {
            return shrinks
                ? "arrow.down.and.line.horizontal.and.arrow.up"
                : "arrow.up.and.line.horizontal.and.arrow.down"
        }
        return nil
    }

    /// Every lineup row's glyph but one with its own icon: Spaces
    /// side by side (#3821).
    private static func lineupIcon(for lua: String) -> String? {
        lua.hasPrefix("KiwiDesk.focus_lineup")
            || lua == KeybindingCatalog.spaceOrLineupLastRow.lua
            || lua == KeybindingCatalog.newLineup().lua
            ? "rectangle.split.2x2" : nil
    }

    /// The symbols the Shortcuts side draws on no command row —
    /// Custom's Lua mark and a sequence's branch mark — for the
    /// resolve guard; a command row's symbol is resolved from the
    /// rows themselves (`ShortcutRowSymbolTests`).
    static let verbSymbols = [
        LuaMark.symbol,
        BranchMark.symbol,
    ]

    /// The symbol a KiwiHub side wears on every surface naming it:
    /// its Shortcuts row, Simple's keys and the menu bar rows (#3284).
    static func sideSymbol(_ side: KiwiHubSide) -> String {
        switch side {
        case .windows: "rectangle.2.swap"
        case .shortcuts: SettingsDestination.shortcuts.symbol
        case .view: "slider.horizontal.3"
        case .spaces: ComposedSymbol.desktopOverview.name
        case .clipboard: "clipboard"
        }
    }

    /// Extracts the first quoted argument from a Lua call string.
    private static func quotedArg(in lua: String) -> String? {
        guard let open = lua.range(of: "(\"") else { return nil }
        let rest = lua[open.upperBound...]
        guard let close = rest.range(of: "\"") else { return nil }
        return String(rest[..<close.lowerBound])
    }

    /// Formats key combo string into glyphs (`ComboSymbols`, `KeyCombo`).
    static func glyphs(_ combo: String) -> String {
        guard let parsed = KeyCombo.parse(combo) else {
            return combo
        }
        return ChordGlyphs.render(
            parsed,
            layoutChar: LayoutKeyGlyph.char
        )
    }
}

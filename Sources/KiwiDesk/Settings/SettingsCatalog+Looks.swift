import KiwiDeskCore

// Settings catalog declarations for Looks & Animations.

/// Looks & Animations catalog controls (#678 Phase 3).
struct ColorsControls: Sendable {
    let sharedLook = SettingsControl("looks.shared.title", "Shared look")
    let looksShelf = SettingsControl("looks.card.title", "Look")
    /// The palettes' drawer in Colors & glass (#4152 ▸ lane 4).
    let paletteShelf = SettingsDrawer(
        "palettes.title",
        "Color palette",
        children: PaletteDrawerControls()
    )
    /// Every colour, Liquid Glass and the sheen, in one section
    /// (#2389): the Fill and the glass open (#2593), the palettes
    /// and the other colours in a drawer each.
    let colorsAndGlass = SettingsControl(
        "colors.colors_and_glass.title",
        "Colors & glass"
    )
    /// Every colour group but the Fill, shut on every visit
    /// (#2593), declared with its rows so a hit inside it opens
    /// it (#1250).
    let colorsDrawer = SettingsDrawer(
        "colors.colors_drawer.title",
        "Colors",
        children: ColorsDrawerControls()
    )
    let motionCard = SettingsControl(
        "behavior.animations.title",
        "Animations"
    )
    /// The app-wide card after Animations (#3218).
    let spaceSwitchCard = SettingsControl(
        "animations.space_switch.title",
        "Switching Spaces"
    )
    let spaceTransition = SettingsControl(
        "animations.space_transition",
        "Space switches"
    )
    let spaceScrollTransition = SettingsControl(
        "animations.space_scroll_transition",
        "Step between Spaces (mouse or trackpad)"
    )
    let animationSpeed = SettingsControl(
        "behavior.animations.speed",
        "Animation speed"
    )
    /// Declared with its children so a hit on one of its rows
    /// opens the drawer (#1250, #277).
    let motionMore = SettingsDrawer(
        "animations.more",
        "More animation settings",
        children: MotionMoreControls()
    )
}

/// Animations ▸ More animation settings rows, keyed on their
/// census label keys and declared in `ColorsRowOrder.motionMore`'s
/// order.
struct MotionMoreControls: Sendable {
    let animateWindows = SettingsControl(
        "behavior.animations.master",
        "Animate windows"
    )
    let animateWindowResizes = SettingsControl(
        "behavior.animations.window_resize",
        "Animate window resizes"
    )
    let animateWindowSwaps = SettingsControl(
        "behavior.animations.window_swap",
        "Animate window swaps"
    )
    let animateLayoutReflows = SettingsControl(
        "behavior.animations.relayout",
        "Animate layout reflows"
    )
    let animateStateChanges = SettingsControl(
        "behavior.animations.state_change",
        "Animate float, Pocket & maximize"
    )
}

/// Colors & glass ▸ Color palette rows, keyed on their census label
/// keys. A menu item has no row of its own, so its hit lands on the
/// My palettes heading.
struct PaletteDrawerControls: Sendable {
    let saveCurrent = SettingsControl(
        "palettes.save_current",
        "Save current colors as…"
    )
    let importPalette = SettingsControl("palettes.import", "Import…")
    let neonGlow = SettingsControl(
        "palettes.neon_glow_hint",
        "Pair with Glow"
    )
    let rename = SettingsControl("palettes.rename", "Rename…")
    let export = SettingsControl("palettes.export", "Export…")
    let delete = SettingsControl("palettes.delete", "Delete")
}

/// Colors & glass ▸ Colors (#2389, #2593): each group's title,
/// then its rows keyed on their census label keys, in the
/// drawer's order. Each role group's colour lands on its group's
/// title, since the two wells share one drawn label.
struct ColorsDrawerControls: Sendable {
    /// The two role groups (#1857).
    let accentGroup = SettingsControl("colors.accent.title", "Accent")
    let secondAccentGroup = SettingsControl(
        "colors.second_accent.title",
        "Second accent"
    )
    let tintActiveItem = SettingsControl(
        "kiwishelf.color.active_item",
        "Active item"
    )
    let tintHighlight = SettingsControl(
        "kiwishelf.color.highlight",
        "Highlight"
    )
    let tintHoverFill = SettingsControl(
        "kiwishelf.color.hover_fill",
        "Hover fill"
    )
    let tintFocusBorder = SettingsControl("border.title", "Focus border")
    let tintFocusedWindow = SettingsControl(
        "space_bar.color.focused_item",
        "Focused window"
    )
    let tintFrontAppIndicator = SettingsControl(
        "space_bar.color.focused_highlight",
        "Front app indicator"
    )
    let kiwishelfGroup = SettingsControl(
        "kiwishelf.colors.title",
        "KiwiShelf colors"
    )
    let tintShelfItem = SettingsControl("kiwishelf.color.item", "Item")
    let tintShelfHoverItem = SettingsControl(
        "kiwishelf.color.hover_item",
        "Hover item"
    )
    let tintShelfBorder = SettingsControl("kiwishelf.color.border", "Border")
    let tintGroupBadge = SettingsControl(
        "kiwishelf.color.group_badge",
        "Group badge"
    )
    let tintBadgeText = SettingsControl(
        "kiwishelf.color.badge_text",
        "Badge text"
    )
    let tintHandle = SettingsControl("kiwishelf.color.handle", "Handle")
    let windowMarksGroup = SettingsControl(
        "colors.window_marks.title",
        "Window marks"
    )
    let tintUnfocusedBorder = SettingsControl(
        "border.color.unfocused",
        "Unfocused windows"
    )
    let tintStickyMark = SettingsControl("sticky.color", "Sticky")
    let tintFloatingMark = SettingsControl("floating.color", "Floating")
    let tintPocketMark = SettingsControl("pocket.color", "Pocket")
}

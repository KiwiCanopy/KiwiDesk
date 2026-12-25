import KiwiDeskCore

/// Catalog declarations for the Mouse & Trackpad destination (#4152 ▸
/// lane 5a), in card order. The Mouse and Trackpad cards are titled
/// by the Natural scrolling row each leads with (#3183).
struct MouseTrackpadControls: Sendable {
    let naturalMouse = SettingsControl(
        "shortcuts.gestures.scroll.mouse",
        "Mouse"
    )
    /// Both cards' rows; the Mouse card's carry the anchor (#3301).
    let gestureBindings = SettingsControl(
        "shortcuts.gestures.rows",
        "Gestures"
    )
    let naturalTrackpad = SettingsControl(
        "shortcuts.gestures.scroll.trackpad",
        "Trackpad"
    )
    let longSwipes = SettingsControl(
        "shortcuts.gestures.scroll.long_swipes",
        "Long two-finger swipes move focus further"
    )
    /// Long swipes' Step length slider (#3505).
    let stepLength = SettingsControl(
        "shortcuts.gestures.scroll.step_length",
        "Step length"
    )
    let hoverFocus = SettingsControl(
        "behavior.mouse.hover_focus",
        "Focus follows the pointer"
    )
    let hoverFocusOptions = SettingsDrawer(
        "behavior.mouse.hover_focus.options",
        "Hover delay",
        children: HoverFocusOptionControls()
    )
    let followsFocus = SettingsControl(
        "behavior.mouse.follows_focus",
        "Pointer follows focus"
    )
    let gesturesOnWindows = SettingsControl(
        "shortcuts.gestures.group.windows",
        "On your windows"
    )
    let gesturesOnShelf = SettingsControl(
        "shortcuts.gestures.group.shelf",
        "On the KiwiShelf"
    )
}

/// Focus follows the pointer's options row.
struct HoverFocusOptionControls: Sendable {
    let hoverFocusDelay = SettingsControl(
        "behavior.mouse.hover_focus_delay",
        "Hover delay"
    )
}

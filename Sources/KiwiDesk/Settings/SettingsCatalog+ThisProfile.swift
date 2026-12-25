import KiwiDeskCore

// Settings catalog declarations for the "This Profile" sidebar group.

struct SpacesControls: Sendable {
    let spacesCard = SettingsControl("spaces.title", "Spaces")
    let lineupsCard = SettingsControl("lineups.title", "Lineups")
    /// Detail panel per-Space preview (#794).
    let spacePreview = SettingsControl(
        "spaces.preview.title",
        "This Space's layout"
    )
}

struct LayoutDefaultsControls: Sendable {
    let minWindowSize = SettingsControl(
        "layout_defaults.min_window_size",
        "Minimum window size"
    )
    let minSizePerLayout = SettingsDrawer(
        "layout_defaults.min_size.per_layout",
        "Per layout",
        children: MinSizeDrawerControls()
    )
    /// The Maximize card, its columns (#3062) and its follow-focus
    /// row (#3280), each a search and link anchor, and the drawer
    /// holding the shapes of screens not connected.
    let maximizeCard = SettingsControl(
        "layout_defaults.maximize.title",
        "Maximize"
    )
    let maximizeHeightShare = SettingsControl(
        "layout_defaults.maximize.height_share",
        "Width when maximizing height"
    )
    let maximizeWidthShare = SettingsControl(
        "layout_defaults.maximize.width_share",
        "Height when maximizing width"
    )
    let maximizeAnchor = SettingsControl(
        "layout_defaults.maximize.anchor",
        "Maximize from"
    )
    let maximizeFollowFocus = SettingsControl(
        "layout_defaults.maximize.follow_focus",
        "Maximize follows focus"
    )
    let maximizeShowBars = SettingsControl(
        "layout_defaults.maximize.show_bars",
        "Show bars at the screen edge"
    )
    let maximizeOtherShapes = SettingsDrawer(
        "layout_defaults.maximize.other_shapes",
        "Other screen shapes"
    )
    let livePreview = SettingsDrawer(
        "layout_defaults.live_preview",
        "Live preview",
        opensOnOwnTitle: true,
        children: LivePreviewControls()
    )
}

/// The live preview's one control (#4152 ▸ lane 7).
struct LivePreviewControls: Sendable {
    let windowCount = SettingsControl(
        "layout_defaults.preview_windows",
        "Window count"
    )
}

/// The minimum window size's "Per layout" drawer (#2237): one
/// child per layout and axis, each a search anchor.
struct MinSizeDrawerControls: Sendable {
    let stackWidth = SettingsControl(
        "layout_defaults.min_size.stack_width",
        "Stack width"
    )
    let stackHeight = SettingsControl(
        "layout_defaults.min_size.stack_height",
        "Stack height"
    )
    let gridWidth = SettingsControl(
        "layout_defaults.min_size.grid_width",
        "Grid width"
    )
    let gridHeight = SettingsControl(
        "layout_defaults.min_size.grid_height",
        "Grid height"
    )
    let trackWidth = SettingsControl(
        "layout_defaults.min_size.track_width",
        "Track width"
    )
    let trackHeight = SettingsControl(
        "layout_defaults.min_size.track_height",
        "Track height"
    )
    let bspWidth = SettingsControl(
        "layout_defaults.min_size.bsp_width",
        "BSP width"
    )
    let bspHeight = SettingsControl(
        "layout_defaults.min_size.bsp_height",
        "BSP height"
    )
    let scrollingWidth = SettingsControl(
        "layout_defaults.min_size.scrolling_width",
        "Scrolling width"
    )
    let scrollingHeight = SettingsControl(
        "layout_defaults.min_size.scrolling_height",
        "Scrolling height"
    )
    let floatingWidth = SettingsControl(
        "layout_defaults.min_size.floating_width",
        "Floating width"
    )
    let floatingHeight = SettingsControl(
        "layout_defaults.min_size.floating_height",
        "Floating height"
    )
}

struct ScreensControls: Sendable {
    let spacePlacement = SettingsControl(
        "monitors.space_placement",
        "Space placement"
    )
    /// The split editor, or the hint standing in for it while no
    /// screen is selected (#3616).
    let screenAreas = SettingsControl(
        "monitors.areas.label",
        "Screen areas"
    )
    let orphanPins = SettingsControl(
        "monitors.orphan_pins.title",
        "Pinned Spaces waiting for a screen"
    )
    /// This Mac's default profile per screen count (#3648).
    let newScreens = SettingsControl(
        "screens.new_screens.title",
        "New screens"
    )
    let screenFingerprints = SettingsDrawer(
        "monitors.advanced.title",
        "Screen fingerprints"
    )
}

struct GapEdgeControls: Sendable {
    let edgeTop = SettingsControl("gaps.top", "Top")
    let edgeBottom = SettingsControl("gaps.bottom", "Bottom")
    let edgeLeft = SettingsControl("gaps.left", "Left")
    let edgeRight = SettingsControl("gaps.right", "Right")
}

struct GapAxisControls: Sendable {
    let axisHorizontal = SettingsControl(
        "gaps.horizontal",
        "Horizontal"
    )
    let axisVertical = SettingsControl("gaps.vertical", "Vertical")
}

/// Gaps & Borders catalog controls (#678 Phase 3, #754).
struct GapsAndBordersControls: Sendable {
    let gapsCard = SettingsControl("gaps.title", "Gaps")
    let gapsPerEdge = SettingsDrawer(
        "gaps.per_edge",
        "Per-edge…",
        children: GapEdgeControls()
    )
    let gapsPerAxis = SettingsDrawer(
        "gaps.per_axis",
        "Per-axis…",
        children: GapAxisControls()
    )
    let bordersCard = SettingsControl(
        "border.shared.title",
        "Shared by all borders"
    )
    let dragCard = SettingsControl("drag.title", "Drag & drop")
    let dragGhost = SettingsControl("drag.ghost", "Ghost")
    let dragDropZone = SettingsControl(
        "drag.drop_zone",
        "Drop zone"
    )
    let focusBorder = SettingsControl(
        "border.title",
        "Focus border"
    )
    /// The focus border card's options (#4152 ▸ Ruling 9).
    let focusBorderOptions = SettingsDrawer(
        "border.options",
        "Glow and unfocused windows",
        children: FocusBorderOptionControls()
    )
    /// The sticky and floating windows' card: both marks'
    /// switches (#1799).
    let stickyWindows = SettingsControl(
        "sticky_floating.title",
        "Sticky & floating windows"
    )
}

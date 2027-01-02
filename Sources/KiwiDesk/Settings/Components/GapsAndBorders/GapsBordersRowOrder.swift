/// Display order for Gaps & Borders settings rows
/// (`GapsAndBordersCensusRenderTests`, #678 Phase 3, #754).
enum GapsBordersRowOrder {
    /// Each gap group's checkbox, slider and edges.
    static let gaps: [SettingKey] = [
        .gaps(.outerBorder),
        .gaps(.outer),
        .gaps(.outerTop),
        .gaps(.outerBottom),
        .gaps(.outerLeft),
        .gaps(.outerRight),
        .gaps(.innerBorder),
        .gaps(.inner),
        .gaps(.innerHorizontal),
        .gaps(.innerVertical),
    ]

    /// Every window stroke's width and corners (#754, #1742).
    static let borders: [SettingKey] = [
        .borders(.borderWidth),
        .borders(.borderCorner),
    ]

    /// Focus border setting keys (#754).
    static let focusBorder: [SettingKey] = [
        .borders(.borderEnabled),
        .borders(.borderGlow),
        .borders(.borderGlowSizeAuto),
        .borders(.borderGlowSize),
        .borders(.borderUnfocusedEnabled),
    ]

    static let stickyWindows: [SettingKey] = [
        .borders(.stickyMark),
        .borders(.floatingMark),
    ]

    /// Drag-and-drop visual setting keys (#754).
    static let dragAndDrop: [SettingKey] = [
        .borders(.dragDropZoneEnabled),
        .borders(.dragGhostEnabled),
    ]

    /// Row order mapped by container.
    static let byContainer: [SettingsContainer: [SettingKey]] = [
        .gaps: gaps,
        .borders: borders,
        .focusBorder: focusBorder,
        .stickyWindows: stickyWindows,
        .dragAndDrop: dragAndDrop,
    ]

    /// Containers rendered with bespoke SwiftUI views: the lists
    /// above record membership for the placement table and search,
    /// but editing one moves nothing on screen (the edge
    /// `gui-census.md` warns about). A container that becomes a real `ForEach`
    /// leaves this set in the same change.
    static let bespokeContainers: Set<SettingsContainer> = [
        .gaps,
        .borders,
        .focusBorder,
        .stickyWindows,
        .dragAndDrop,
    ]
}

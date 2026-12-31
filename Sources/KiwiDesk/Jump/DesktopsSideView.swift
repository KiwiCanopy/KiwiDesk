import AppKit
import KiwiDeskCore
import SwiftUI

/// KiwiHub's Desktops side (#1229, #3570 ruling 4): one column per
/// screen in physical left-to-right order, the screen's name as its
/// header, the Spaces of the Desktop it shows below (#4229). The
/// columns share the panel's width down to a floor past which the
/// row of screens scrolls sideways, never wrapping; past the height
/// cap each column scrolls down.
struct DesktopsSideView: View {
    let state: DesktopsState
    let icons: [pid_t: NSImage]
    let onPlace: (DesktopsPlace, Int, NSEvent.ModifierFlags) -> Void
    let onWindow: (WindowID, DesktopsPlace, Int, NSEvent.ModifierFlags) -> Void
    let onMore: (DesktopsPlace, Bool) -> Void
    let onDrop: ([WindowID], DesktopsPlace) -> Void
    /// A lineup on the strip was clicked (#4229).
    let onLineup: (String) -> Void
    /// VoiceOver's move into a line's Space, showing a lineup (#4472).
    let onMoveToLineup: (String, DesktopsPlace) -> Void
    /// The panel's VoiceOver action for ⌘,.
    let onSettings: () -> Void
    /// The pointer's lift over a line or an icon (#3209).
    let pointer: DesktopsPointer
    /// What the strip's ⌘ numbers ask before they show (#4269).
    let layer: JumpLayerKeys

    private var geometry: DesktopsGeometry { state.geometry }

    var body: some View {
        VStack(spacing: 0) {
            if geometry.strip > 0 {
                LineupStripView(
                    state: state,
                    pointer: pointer,
                    layer: layer,
                    onShow: onLineup
                )
            }
            columns.frame(height: geometry.columnsHeight)
        }
        .desktopTitleHints()
        .accessibilityAction(
            named: Text(DesktopsText.editInSettings),
            onSettings
        )
    }

    private var columns: some View {
        ViewLine(
            selected: state.place.map { DesktopsScrollID.screen($0.screen) },
            inset: DesktopsGeometry.rowInset
        ) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(state.overview.screens.indices, id: \.self) {
                    screen in
                    if screen > 0 {
                        PanelDivider(
                            axis: .vertical,
                            length: geometry.columnsHeight
                                - 2 * DesktopsGeometry.sidePadding
                        )
                    }
                    column(screen).id(DesktopsScrollID.screen(screen))
                }
            }
            .padding(.vertical, DesktopsGeometry.sidePadding)
        }
    }

    private func column(_ screen: Int) -> some View {
        let row = state.overview.screens[screen]
        return VStack(alignment: .leading, spacing: DesktopsGeometry.headerGap)
        {
            Self.header(row)
            // The selected line stays clear of the column's fade.
            FadingColumn(
                selected: selected(in: screen),
                ids: ids(of: screen)
            ) {
                lines(screen)
            }
            .frame(height: geometry.body, alignment: .top)
        }
        .frame(width: geometry.columns[screen], alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Self.title(row))
    }

    private func lines(_ screen: Int) -> some View {
        DesktopColumnView(
            state: state,
            screen: screen,
            geometry: geometry,
            width: geometry.columns[screen],
            icons: icons,
            onPlace: onPlace,
            onWindow: onWindow,
            onMore: onMore,
            onDrop: onDrop,
            onMoveToLineup: onMoveToLineup,
            pointer: pointer
        )
    }

    /// The scroll id kept in view: the selected line, else the first
    /// one the selected lineup outlines in this column.
    private func selected(in screen: Int) -> DesktopsScrollID? {
        guard let place = state.place else {
            return state.columnOrder(screen: screen)
                .first(where: state.outlines).map { .line($0) }
        }
        return place.screen == screen ? .line(place) : nil
    }

    /// A column's scroll ids top to bottom.
    private func ids(of screen: Int) -> [DesktopsScrollID] {
        state.columnOrder(screen: screen).map { .line($0) }
    }

    /// The screen's name, its position added where a twin shares it.
    static func title(_ row: DesktopOverview.Screen) -> String {
        ScreenLabel.named(row.name, at: row.position)  // #3496
    }

    /// The column's header: the screen's name, and "main" on the
    /// screen with the menu bar. No "here": the starting selection
    /// says where KiwiHub opened (#3572 ruling 4).
    static func header(_ row: DesktopOverview.Screen) -> some View {
        HStack(spacing: 6) {
            Image(systemName: ConceptSymbol.screen)
                .font(.caption2)
                .accessibilityHidden(true)
            Text(Self.title(row))
                .font(.caption.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if row.isMain {
                Text(DesktopsText.main)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .frame(height: DesktopsGeometry.headerHeight)
        .padding(.horizontal, DesktopsGeometry.columnInset + 4)
    }
}

/// The Desktops side's scroll ids, one space for its nested
/// scrolls: a reveal resolves a bare index in whichever scroll
/// holds it, and nudged another (#3164).
enum DesktopsScrollID: Hashable {
    case screen(Int)
    case line(DesktopsPlace)
}

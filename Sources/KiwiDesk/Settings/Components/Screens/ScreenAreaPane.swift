import Foundation
import KiwiDeskCore
import SwiftUI

/// One area of a screen card (#3517 ruling 24), or a whole
/// screen's one pane: the unit of click, drop, readout and
/// VoiceOver. The card owns the plate, outline, glow and rise.
struct ScreenAreaPane: View {
    @ObservedObject var model: SettingsModel
    let display: Display
    let rows: ScreensFamilyRows
    /// The area's id, nil while the screen is whole.
    let area: Int?
    /// The key a pin to this pane stores.
    let key: String
    /// The Follows main strip's lines a whole main card's pane draws
    /// under its header (#3805); 0 for none.
    var stripLines = 0
    let size: CGSize
    let corners: RectangleCornerRadii
    /// The area giving way in an open Adjust… popover.
    let givesWay: Bool
    @Binding var selection: ScreenSelection?
    let act: (ScreenAreaAction) -> Void
    /// A menu's Split or Merge landed here: take the focus.
    let focusRequest: ScreenSelection?
    /// Tells the card a dragged Space came over this pane or left.
    let onTargeted: (Bool) -> Void
    @State private var targeted = false
    @State private var showingOverflow = false
    @State private var hovering = false
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(
            alignment: .leading,
            spacing: ScreenCardChips.stackSpacing
        ) {
            header
            if stripLines > 0 {
                FollowsMainStrip(
                    model: model,
                    rows: rows,
                    width: max(
                        0,
                        size.width - ScreenCardChips.cardPadding * 2
                    ),
                    lines: stripLines
                )
                .padding(.top, stripPad(FollowsMainStrip.gapAbove))
                .padding(.bottom, stripPad(FollowsMainStrip.gapBelow))
            }
            chips
        }
        .padding(ScreenCardChips.cardPadding)
        .frame(
            width: size.width,
            height: size.height,
            alignment: .topLeading
        )
        // A ground signal under the chips, never over them (#1240).
        .background(dropWash)
        .overlay(edge)
        .overlay(
            SelectionStroke(
                selected: isSelected,
                shape: shape,
                style: .tint,
                lineWidth: SettingsTheme.screenCardStrokeSelected
            )
        )
        .contentShape(shape)
        .onHover { hovering = $0 }
        .dropDestination(for: DraggableSpace.self) { items, _ in
            pin(items)
        } isTargeted: { inside in
            targeted = inside
            onTargeted(inside)
        }
        .onTapGesture { toggleSelection() }
        // A pane is a stop on the keyboard path: Space or Return
        // selects it, as a click does, and its menu takes ⌃. there.
        .focusable()
        .focused($focused)
        // A click must not ring the pane (#996): its chips and the
        // overflow button are focusable inside it.
        .onChange(of: focused) { _, now in
            guard now,
                ClickBornFocus.isClickBorn(focusMayBeADescendant: true)
            else { return }
            focused = false
        }
        .onChange(of: focusRequest) { _, request in
            if request == ScreenSelection(display: display.id, area: area) {
                focused = true
            }
        }
        .onKeyPress(.space) {
            toggleSelection()
            return .handled
        }
        .onKeyPress(.return) {
            toggleSelection()
            return .handled
        }
        // The full name too: a narrow pane drops or truncates it.
        .help(
            isSplit
                ? model.areaName(area, on: display) + "\n" + readout : readout
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.areaName(area, on: display))
        .accessibilityValue(readout)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityAction(named: selectActionName) {
            toggleSelection()
        }
        .modifier(
            AreaMenu(
                model: model,
                display: display,
                area: area,
                act: act
            )
        )
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(cornerRadii: corners)
    }

    private var isSplit: Bool { area != nil }

    private var isMain: Bool { model.mainDisplay?.id == display.id }

    private var isSelected: Bool {
        selection == ScreenSelection(display: display.id, area: area)
    }

    /// A whole screen's one pane carries its name; a split card
    /// names it once in its band (`ScreenCardBand`, #3697).
    private var leads: Bool { !isSplit }

    /// A strip gap less the chip stack's own spacing.
    private func stripPad(_ gap: CGFloat) -> CGFloat {
        gap - ScreenCardChips.stackSpacing
    }

    /// The room above the chips: the header, the name, or none.
    private var chipHeader: CGFloat {
        if leads {
            let strip =
                stripLines > 0 ? FollowsMainStrip.room(lines: stripLines) : 0
            return ScreenCardChips.headerHeight + strip
        }
        return nameLine == nil ? 0 : ScreenCardChips.areaNameLine
    }

    /// A whole screen's header, else a split pane's area name,
    /// which a click passes through and VoiceOver hears on the label.
    @ViewBuilder private var header: some View {
        if leads {
            let anyFits = model.anyScreenOrderFits
            ScreenCardHeader(
                number: model.screenNumber(of: display),
                count: model.screenNumberCount,
                label: L("monitor_card.number.ax", "Screen number"),
                fits: {
                    model.screenNumberFits(
                        $0,
                        for: display,
                        anyFits: anyFits
                    )
                },
                pick: { model.useScreenNumber($0, for: display) },
                name: model.screenLabel(display),
                isMain: isMain
            )
        } else if let label = nameLine {
            Text(label)
                .font(.caption2)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(
                    isSelected ? SettingsTheme.ink : SettingsTheme.ink2
                )
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: ScreenCardChips.areaNameLine)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// A split pane's area name where it has room for it (#3697,
    /// owner); nil on a whole screen, a narrow pane or no name.
    private var nameLine: String? {
        guard ScreenCardChips.namesArea(in: size), let area else {
            return nil
        }
        return model.areaLabel(area, on: display)
    }

    @ViewBuilder private var chips: some View {
        let assignments = rows.chips(on: key)
        if assignments.isEmpty {
            Text(L("monitor_card.drop_here", "Drop a Space here"))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        } else {
            let split = ScreenCardChips.split(
                assignments,
                in: size,
                header: chipHeader
            )
            HStack(alignment: .top, spacing: ScreenCardChips.spacing) {
                WrapChips(split.shown) { entry in
                    chip(entry)
                }
                if split.overflow > 0 {
                    overflowChip(assignments, split.overflow)
                }
            }
        }
    }

    private func chip(_ entry: SpaceAssignment) -> some View {
        SpaceAssignmentChip(
            model: model,
            space: entry.space,
            kind: entry.kind,
            displays: rows.orderedDisplays
        )
    }

    /// The chips this pane has no room for, reachable rather than
    /// clipped away, with their clear button and menu.
    private func overflowChip(
        _ all: [SpaceAssignment],
        _ count: Int
    ) -> some View {
        Button {
            showingOverflow = true
        } label: {
            Text(L("monitor_card.more_spaces", "+%1$d", count))
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(SettingsTheme.ink)
                .lineLimit(1)
                .frame(width: ScreenCardChips.markerWidth)
                .padding(.vertical, 3)
                .hoverHighlight(
                    cornerRadius: ScreenCardChips.chipHeight / 2,
                    padding: 0
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            isSplit
                ? L(
                    "monitor_card.more_spaces.area.axlabel",
                    "More Spaces in this area: %1$d",
                    count
                )
                : L(
                    "monitor_card.more_spaces.axlabel",
                    "More Spaces on this screen: %1$d",
                    count
                )
        )
        .popover(isPresented: $showingOverflow) {
            WrapChips(all) { entry in
                chip(entry)
            }
            .frame(width: 240)
            .padding(12)
        }
    }

    @ViewBuilder private var dropWash: some View {
        if targeted {
            shape.fill(.tint.opacity(0.2))
        }
    }

    /// The drop's tint edge, else the hover edge on a split card —
    /// where it says which area a click will hit — and on the area
    /// giving way in Adjust…; a whole screen's hover is the card's.
    @ViewBuilder private var edge: some View {
        if targeted {
            shape.strokeBorder(
                .tint,
                lineWidth: SettingsTheme.screenCardStroke
            )
        } else if isSplit, (hovering && isEnabled) || givesWay {
            shape.strokeBorder(
                SettingsTheme.hoverEdge,
                lineWidth: SettingsTheme.hoverEdgeStroke
            )
        }
    }

    /// What the pane holds and the Space its area shows (#3517).
    private var readout: String {
        ScreenReadout.sentence(
            held: rows.held(on: key, isMain: isMain),
            showing: model.showingSpace(inArea: key, on: display.id)
        )
    }

    private var selectActionName: String {
        switch (isSelected, isSplit) {
        case (true, false):
            L("monitors.deselect", "Deselect this screen")
        case (false, false):
            L("monitors.select", "Select this screen to edit it")
        case (true, true):
            L("monitors.area_deselect", "Deselect this area")
        case (false, true):
            L("monitors.area_select", "Select this area to edit it")
        }
    }

    private func toggleSelection() {
        let mine = ScreenSelection(display: display.id, area: area)
        selection = isSelected ? nil : mine
    }

    /// Pins dropped Spaces to this pane's key (#36, #3517).
    private func pin(_ items: [DraggableSpace]) -> Bool {
        var assigned = false
        for item in items {
            let space = SpaceID(item.raw)
            guard model.config.spaces.contains(space) else {
                continue
            }
            model.place(space, .screen(key))
            assigned = true
        }
        return assigned
    }
}

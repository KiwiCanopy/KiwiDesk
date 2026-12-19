import KiwiDeskCore
import SwiftUI

/// The Follows main screen strip across the top of the main card
/// (#3805, ui-designer): the Spaces no pin places, behind their
/// label, in a recessed well that a dragged Space drops on to
/// unpin. Drawn only while the desk has two or more screens
/// (`ScreensFamilyRows.showsStrip`).
struct FollowsMainStrip: View {
    @ObservedObject var model: SettingsModel
    let rows: ScreensFamilyRows
    let width: CGFloat
    let lines: Int
    @State private var targeted = false
    @State private var showingOverflow = false

    /// The well's inner padding, vertical and horizontal.
    nonisolated static let padV: CGFloat = 3
    nonisolated static let padH: CGFloat = 6
    /// The room above the strip, under the card's header, and
    /// below it, above the body.
    nonisolated static let gapAbove: CGFloat = 4
    nonisolated static let gapBelow: CGFloat = 6
    /// The label counts as this many chip slots on a line.
    nonisolated private static let labelSlots = 2

    /// The well's height for `lines` lines of chips.
    nonisolated static func height(lines: Int) -> CGFloat {
        padV * 2 + CGFloat(lines) * ScreenCardChips.chipHeight
            + CGFloat(max(0, lines - 1)) * ScreenCardChips.spacing
    }

    /// The card's height the strip takes, its gaps included.
    nonisolated static func room(lines: Int) -> CGFloat {
        gapAbove + height(lines: lines) + gapBelow
    }

    /// Chip slots on one line of a well `width` wide.
    nonisolated private static func perLine(_ width: CGFloat) -> Int {
        let usable = max(0, width - padH * 2)
        let step = ScreenCardChips.minChipWidth + ScreenCardChips.spacing
        let slots = Int((usable + ScreenCardChips.spacing) / step)
        return max(labelSlots + 1, slots)
    }

    /// The lines the strip draws for `count` Spaces: as many as its
    /// label and chips need, two at most.
    nonisolated static func lines(count: Int, width: CGFloat) -> Int {
        let slots = perLine(width)
        let needed = (count + labelSlots + slots - 1) / slots
        return min(2, max(1, needed))
    }

    private enum Item: Hashable {
        case label
        case chip(SpaceID)
        case more(Int)
    }

    var body: some View {
        WrapChips(items) { item in
            switch item {
            case .label: label
            case .chip(let space): chip(space)
            case .more(let count): overflowChip(count)
            }
        }
        .padding(.vertical, Self.padV)
        .padding(.horizontal, Self.padH)
        .frame(
            width: width,
            height: Self.height(lines: lines),
            alignment: .topLeading
        )
        .clipped()
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    targeted
                        ? AnyShapeStyle(.tint.opacity(0.2))
                        : AnyShapeStyle(SettingsTheme.chipRest)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(
                    targeted
                        ? AnyShapeStyle(.tint)
                        : AnyShapeStyle(SettingsTheme.hairline),
                    lineWidth: targeted ? 2 : 1
                )
        )
        .dropDestination(for: DraggableSpace.self) { items, _ in
            unpin(items)
        } isTargeted: { hovering in
            targeted = hovering
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            L("monitor_card.follows_main", "Follows main screen")
        )
    }

    /// The label, then the chips that fit, then a "+N" for the rest.
    private var items: [Item] {
        let spaces = rows.followingMain
        let capacity = lines * Self.perLine(width) - Self.labelSlots
        let shown = OverflowSplit.shown(
            of: spaces.count,
            fitting: capacity,
            withMarker: capacity - 1
        )
        let more = spaces.count - shown
        return [.label] + spaces.prefix(shown).map(Item.chip)
            + (more > 0 ? [.more(more)] : [])
    }

    private var label: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.right")
                .font(.system(size: 9))
            Text(L("monitor_card.follows_main", "Follows main screen"))
                .font(.caption2)
                .fontWeight(.semibold)
                .lineLimit(1)
        }
        .foregroundStyle(SettingsTheme.ink2)
        .frame(height: ScreenCardChips.chipHeight)
        .accessibilityHidden(true)
    }

    private func chip(_ space: SpaceID) -> some View {
        SpaceAssignmentChip(
            model: model,
            space: space,
            kind: .unpinned,
            displays: rows.orderedDisplays
        )
    }

    /// The Spaces the strip has no room for, reachable in a popover.
    private func overflowChip(_ count: Int) -> some View {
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
            L(
                "monitor_card.more_following.axlabel",
                "More Spaces following the main screen: %1$d",
                count
            )
        )
        .popover(isPresented: $showingOverflow) {
            WrapChips(rows.followingMain) { space in
                chip(space)
            }
            .frame(width: 240)
            .padding(12)
        }
    }

    private func unpin(_ items: [DraggableSpace]) -> Bool {
        var unpinned = false
        for item in items {
            let space = SpaceID(item.raw)
            guard model.config.spaces.contains(space) else { continue }
            model.place(space, .followsMain)
            unpinned = true
        }
        return unpinned
    }
}

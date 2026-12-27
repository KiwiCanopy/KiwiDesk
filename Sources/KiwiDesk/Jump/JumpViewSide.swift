import KiwiDeskCore
import SwiftUI

/// KiwiHub's View side (#2229, #2309): the Layout, Profile and
/// KiwiVision lines, each one line under its heading. The line's
/// Settings page and Keep sit in the panel's footer row.
struct JumpViewSide: View {
    let list: ViewPickList
    let settings: TilingSettings
    /// The held ⌘ and the item the pointer lifts (#2365), read in
    /// this body alone (#4016).
    let input: JumpInput
    let layer: JumpLayerKeys
    /// The field names a profile and keeps the digits (#2359).
    let isNaming: Bool
    /// An item was clicked: the model selects it and its one apply
    /// door decides what it does.
    let onApply: (ViewPickList.Item) -> Void
    /// The pointer moved over an item, or left it.
    let onHover: (ViewPickList.Pick) -> Void
    let onHoverEnd: (ViewPickList.Pick) -> Void

    private var selectedLine: ViewPickList.Line? { list.selection?.line }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(list.lines, id: \.self) { line in
                section(line)
            }
        }
        .padding(.vertical, 8)
    }

    private func section(_ line: ViewPickList.Line) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            heading(line)
            ViewLine(
                selected: selectedLine == line ? list.selected?.pick : nil
            ) {
                if line == .layout {
                    tiles
                } else {
                    chips(line)
                }
            }
        }
    }

    private func heading(_ line: ViewPickList.Line) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: ViewPickText.destination(line).symbol)
                    .font(.caption2)
                    .accessibilityHidden(true)
                Text(ViewPickText.title(line))
                    .font(.caption.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            .foregroundStyle(.secondary)
            if line == .layout {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, KeyPanelStyle.selectionInset + 10)
    }

    private var caption: String {
        if list.selection == nil, !JumpSearch.isBlank(list.query) {
            return ViewPickText.noMatch(list.query)
        }
        if let reason = list.items(.layout).first?.inertReason {
            return reason
        }
        return list.layout.map(LayoutPickText.caption) ?? ViewPickText.noSpace
    }

    private var tiles: some View {
        let items = list.items(.layout)
        return HStack(spacing: JumpLayoutTile.spacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) {
                index,
                item in
                if case .layout(let mode) = item.pick {
                    JumpLayoutTile(
                        mode: mode,
                        number: list.number(.layout, index),
                        settings: settings,
                        isSelected: isSelected(.layout, index),
                        isLifted: isLifted(item, .layout, index),
                        isCurrent: item.isCurrent,
                        isDimmed: list.isDimmed(.layout, index)
                            || !item.isApplicable,
                        showsNumber: showsNumber(.layout, index),
                        onActivate: { onApply(item) },
                        onHover: { onHover(item.pick) },
                        onHoverEnd: { onHoverEnd(item.pick) }
                    )
                }
            }
        }
    }

    private func chips(_ line: ViewPickList.Line) -> some View {
        let items = list.items(line)
        return HStack(spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.element.id) {
                index,
                item in
                ViewChip(
                    face: ViewChip.Face(
                        item,
                        on: line,
                        number: list.number(line, index),
                        visionOff: list.visionIsOff
                    ),
                    number: list.number(line, index),
                    isSelected: isSelected(line, index),
                    isLifted: isLifted(item, line, index),
                    isDimmed: list.isDimmed(line, index),
                    showsNumber: showsNumber(line, index),
                    onActivate: { onApply(item) },
                    onHover: { onHover(item.pick) },
                    onHoverEnd: { onHoverEnd(item.pick) }
                )
            }
        }
        .padding(.vertical, 2)
    }

    /// The selected line's ⌘ numbers, while a digit picks (#4274),
    /// save one a shortcut takes (#4269).
    func showsNumber(_ line: ViewPickList.Line, _ index: Int) -> Bool {
        !isNaming && selectedLine == line
            && input.number(on: .view) != nil
            && layer.shown(
                list.number(line, index),
                under: input.pressedModifiers
            ) != nil
    }

    private func isSelected(_ line: ViewPickList.Line, _ index: Int) -> Bool {
        list.selection == ViewPickList.Position(line: line, index: index)
    }

    /// A query-dimmed or inapplicable item takes no click
    /// (`clickItem`, `applyView`), so it takes no lift either.
    private func isLifted(
        _ item: ViewPickList.Item,
        _ line: ViewPickList.Line,
        _ index: Int
    ) -> Bool {
        JumpHover.lifts(
            .item(item.pick),
            hover: input.hover,
            selected: isSelected(line, index),
            clickable: !list.isDimmed(line, index) && item.isApplicable
        )
    }

}

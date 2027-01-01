import AppKit
import KiwiDeskCore
import SwiftUI

/// The Windows side's list: the ranked rows under their section
/// headers, capped at `rowCap` rows, its cut edges fading.
extension JumpPanelView {
    @ViewBuilder var results: some View {
        if model.list.drawnRows == 0 {
            Text(model.emptyText)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .frame(height: JumpRowView.height)
                .padding(.vertical, Self.listPadding)
        } else {
            // Its edges fade where rows run past them, the side's one
            // cue that it scrolls (#3249).
            FadingColumn(
                selected: model.list.selection,
                ids: Array(0..<model.list.rowCount),
                inset: Self.listPadding
            ) {
                VStack(spacing: 0) {
                    // Greyed and never a row the keys reach.
                    if let yours = model.list.yours {
                        JumpYoursLine(
                            entry: yours,
                            icon: model.icons[yours.pid]
                        )
                    }
                    JumpRowsList(model: model)
                }
                .padding(.horizontal, KeyPanelStyle.selectionInset)
            }
            .frame(height: listHeight)
        }
    }

    static func sectionHeader(_ section: JumpList.Section) -> some View {
        Text(JumpRowText.header(section))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, JumpRowView.padding)
            .padding(.bottom, 3)
            .frame(height: Self.headerHeight, alignment: .bottom)
    }

    /// The list's height: what its rows take, up to `rowCap` rows.
    var listHeight: CGFloat {
        Self.listHeight(
            rows: model.list.drawnRows,
            headers: model.list.sectionCount,
            rowCap: model.rowCap
        )
    }

    static func content(rows: Int, headers: Int) -> CGFloat {
        CGFloat(rows) * JumpRowView.height
            + CGFloat(headers) * headerHeight
    }

    static func listHeight(
        rows: Int,
        headers: Int,
        rowCap: Int
    ) -> CGFloat {
        let cap = CGFloat(rowCap) * JumpRowView.height
        return min(content(rows: rows, headers: headers), cap)
            + 2 * listPadding
    }
}

/// The Windows side's rows under their section headers. Its own view,
/// so a held modifier or the pointer's lift redraws the rows and never
/// the panel; each row then skips its body unless its drawn value
/// changed (#4016, `JumpRowRenderSeamTests`).
struct JumpRowsList: View {
    @ObservedObject var model: JumpModel

    var body: some View {
        let list = model.list
        let drawn = model.drawnRows()
        // Eager: a lazy stack left a row below the fold unbuilt, so
        // the selection's scroll found no row to reach.
        return VStack(spacing: 0) {
            ForEach(0..<list.rowCount, id: \.self) { index in
                // One scroll target with its header, so a selection
                // landing on a section's first row brings the header
                // into view with it.
                VStack(spacing: 0) {
                    if let section = list.section(at: index) {
                        JumpPanelView.sectionHeader(section)
                    }
                    row(index, drawn[index])
                }
                .id(index)
            }
        }
    }

    /// Mounted `.equatable()`: a row whose drawn value is unchanged
    /// skips its body (#4016, `JumpRowRenderSeamTests`).
    @ViewBuilder
    func row(_ index: Int, _ drawing: JumpRowDrawing) -> some View {
        switch drawing {
        case .window(let drawn):
            JumpRowView(
                drawn: drawn,
                onActivate: { pick in
                    model.clickRow(index, pick: pick)
                },
                pickModifiers: {
                    model.pickModifiers(NSEvent.modifierFlags)
                },
                onHover: {
                    model.hoverRow(index, pointer: model.currentPointer())
                },
                onHoverEnd: { model.endHover(.row(index)) }
            )
            .equatable()
        case .app(let drawn):
            JumpAppRowView(
                drawn: drawn,
                onActivate: { pick in model.clickRow(index, pick: pick) },
                pickModifiers: {
                    model.pickModifiers(NSEvent.modifierFlags)
                },
                onHover: {
                    model.hoverRow(index, pointer: model.currentPointer())
                },
                onHoverEnd: { model.endHover(.row(index)) }
            )
            .equatable()
        case .more(let drawn):
            JumpMoreRowView(
                drawn: drawn,
                onActivate: { pick in model.clickRow(index, pick: pick) },
                pickModifiers: {
                    model.pickModifiers(NSEvent.modifierFlags)
                },
                onHover: {
                    model.hoverRow(index, pointer: model.currentPointer())
                },
                onHoverEnd: { model.endHover(.row(index)) }
            )
            .equatable()
        }
    }

}

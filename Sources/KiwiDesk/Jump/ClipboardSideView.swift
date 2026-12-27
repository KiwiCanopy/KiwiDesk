import AppKit
import KiwiDeskCore
import SwiftUI

/// The Clipboard side under the field (#4167): the chips, what stops
/// new copies, and the list.
struct ClipboardSideView: View {
    @ObservedObject var model: JumpModel

    var body: some View {
        VStack(spacing: 0) {
            ClipboardChips(model: model)
            PanelDivider()
            if let side = model.clipboard {
                if let warning = ClipboardText.warning(
                    side.recording,
                    pastes: side.pastes
                ) {
                    line(warning)
                    PanelDivider()
                }
                content(side)
            }
        }
    }

    @ViewBuilder
    private func content(_ side: ClipboardSide) -> some View {
        switch side.content {
        case .loading:
            Color.clear.frame(height: Self.plainHeight)
        case .unavailable(let reason):
            unavailable(reason, retries: side.retries)
        case .list(let list) where list.rows.isEmpty:
            sentence(side.isEmptyKnown ? ClipboardText.emptyList(list) : "")
                .frame(minHeight: Self.plainHeight)
        case .list(let list):
            ClipboardList(model: model, list: list)
                .frame(height: Self.listHeight(list, in: model))
        }
    }

    private func unavailable(
        _ reason: ClipboardReading.Reason,
        retries: Bool
    ) -> some View {
        VStack(spacing: 10) {
            sentence(ClipboardText.unavailable(reason))
            if retries {
                KeyPanelChordButton(
                    title: ClipboardText.tryAgain,
                    chord: "↩"
                ) { model.retryClipboard() }
            }
        }
        .padding(.vertical, 10)
    }

    private func sentence(_ text: String) -> some View {
        Text(text)
            .font(.body)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, JumpPanelView.fieldInset)
    }

    private func line(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle")
                .accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, JumpPanelView.fieldInset)
        .padding(.vertical, 8)
    }

    /// One row and the list's padding: a list with nothing in it.
    static let plainHeight = JumpRowView.height + 2 * JumpPanelView.listPadding

    /// What the rows take, up to what the panel leaves them.
    static func listHeight(
        _ list: ClipboardListState,
        in model: JumpModel
    ) -> CGFloat {
        let rows = list.rows.reduce(0) {
            $0 + ClipboardRowView.height($1.item.kind)
        }
        let headers = CGFloat(list.groupCount) * JumpPanelView.headerHeight
        let cap = max(
            model.room.height(.compact) - chrome(model),
            3 * JumpRowView.height
        )
        return min(rows + headers + 2 * JumpPanelView.listPadding, cap)
    }

    /// The panel but its list: the field, the chips, a warning, the
    /// footer and the dividers between them.
    private static func chrome(_ model: JumpModel) -> CGFloat {
        let warns =
            model.clipboard.flatMap {
                ClipboardText.warning($0.recording, pastes: $0.pastes)
            } != nil
        return JumpPanelView.fieldHeight + ClipboardChips.height
            + JumpFooterRow<EmptyView, EmptyView>.height(
                carriesControls: false
            )
            + 3 + (warns ? warningRoom : 0)
    }

    /// Three lines of the warning and its divider: its longest, in
    /// the longest language.
    static let warningRoom: CGFloat = 3 * 17 + 16 + 1
}

/// The rows under their headings. Lazy, since a history has no
/// bound; `ForEach`'s own ids are what a scroll to an unbuilt row
/// finds.
struct ClipboardList: View {
    @ObservedObject var model: JumpModel
    let list: ClipboardListState

    var body: some View {
        // Read here, not in a lazy row: this body draws them.
        let press = Self.press(model.input)
        let hover = model.hover
        let held = model.pressedModifiers
        FadingColumn(
            selected: list.selectedID,
            ids: list.rows.map(\.id),
            inset: JumpPanelView.listPadding
        ) {
            LazyVStack(spacing: 0) {
                ForEach(list.rows) { row in
                    VStack(spacing: 0) {
                        if row.opensGroup { heading(row.group) }
                        view(
                            row,
                            number: press.flatMap { _ in
                                model.layerKeys.shown(
                                    list.number(of: row.id),
                                    under: held
                                )
                            },
                            plain: press?.plain == true,
                            hover: hover
                        )
                    }
                }
            }
            .padding(.horizontal, KeyPanelStyle.selectionInset)
        }
    }

    /// What the rows' numbers pick, nil while a digit picks nothing
    /// (#4274).
    static func press(_ input: JumpInput) -> ClipboardPress? {
        guard
            case .clipboard(.quick(_, let plain)) =
                input.number(on: .clipboard)
        else { return nil }
        return ClipboardPress(plain: plain)
    }

    private func heading(_ group: ClipboardGroup) -> some View {
        Text(ClipboardText.heading(group))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, JumpRowView.padding)
            .padding(.bottom, 3)
            .frame(height: JumpPanelView.headerHeight, alignment: .bottom)
    }

    private func view(
        _ row: ClipboardListState.Row,
        number: Int?,
        plain: Bool,
        hover: JumpHover?
    ) -> some View {
        let id = row.id
        return ClipboardRowView(
            drawn: model.drawn(
                row,
                number: number,
                plain: plain,
                hover: hover
            ),
            onClick: {
                model.clickClipboard(
                    id,
                    modifiers: model.pickModifiers(NSEvent.modifierFlags)
                )
            },
            onPress: { model.pickClipboard(id, $0) },
            onFavorite: { model.favoriteClipboard(id) },
            onDelete: { model.deleteClipboard(id) },
            onHover: {
                model.hoverClipboard(
                    .clip(id),
                    pointer: model.currentPointer()
                )
            },
            onHoverEnd: { model.endHover(.clip(id)) }
        )
        .equatable()
        .onAppear { if row.item.kind == .image { model.loadThumbnail(id) } }
    }
}

extension ClipboardListState {
    /// 1 to 9 for the first nine rows.
    func number(of id: UUID) -> Int? {
        rows.prefix(JumpList.numbered).firstIndex { $0.id == id }
            .map { $0 + 1 }
    }
}

extension JumpModel {
    func hoverClipboard(_ target: JumpHover, pointer: CGPoint) {
        guard scope == .clipboard else { return }
        noteHover(target, pointer: pointer)
    }

    fileprivate func drawn(
        _ row: ClipboardListState.Row,
        number: Int?,
        plain: Bool,
        hover: JumpHover?
    ) -> ClipboardRowDrawn {
        let item = row.item
        let title = ClipboardText.title(row)
        let isSelected = clipboard?.list?.selectedID == item.id
        let now = clipboardDoors.now()
        let known = item.sourceApp.flatMap { clipboard?.appNames[$0] } != nil
        return ClipboardRowDrawn(
            id: item.id,
            kind: item.kind,
            title: JumpTitle.marked(title.text, title.range),
            detail: title.detail,
            icon: known
                ? item.sourceApp.map {
                    AppIconCache.shared.icon(forBundleID: $0)
                } : nil,
            thumbnail: clipboard?.thumbnails[item.id],
            date: ClipboardText.date(row, now: now, calendar: .current),
            fullDate: ClipboardText.fullDate(item.date, calendar: .current),
            digit: number.map { (plain ? "⌥⌘" : "⌘") + "\($0)" },
            isFavorite: item.isFavorite,
            offersPlain: item.hasFormatting,
            isSelected: isSelected,
            isLifted: JumpHover.lifts(
                .clip(item.id),
                hover: hover,
                selected: isSelected,
                clickable: true
            ),
            spoken: clipboardSpoken(row)
        )
    }
}

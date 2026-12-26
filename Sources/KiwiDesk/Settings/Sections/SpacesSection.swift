import AppKit
import KiwiDeskCore
import SwiftUI

/// Profile Spaces management section: list, reorder, modes, and overrides
/// (#68, #678).
struct SpacesSection: View {
    @ObservedObject var model: SettingsModel
    /// Set only for a space that `carriesOverrides` — a plain
    /// empty space still deletes in one click (#205).
    @State var pendingDelete: SpaceID?
    /// Held here, not in the open row, so the dialog outlives the
    /// row closing (#290).
    @State var pendingResetAll: SpaceID?
    /// The page's width, read outside its scroll view: a row too wide
    /// for the page widens that view and all it holds.
    @State var pageWidth: CGFloat?
    /// The width a legacy scroller leaves (`LegacyScrollerGutter`).
    @State var scrollerBound: CGFloat?
    /// The list's drag-to-reorder, shared with Simple's rows.
    @StateObject var reorder = SpaceReorder(listSpace: "spacesList")
    /// The refusal caption each row's name field reports (#1623).
    @State var renameNotices: [SpaceID: SpaceNameNotice] = [:]
    @Environment(\.controlActiveState) var activeState
    @Environment(\.kiwiDeskReduceMotion) var reduceMotion
    /// The row a deletion lands on (`+Remove`), and the button Escape
    /// returns to (`+Overrides`).
    @FocusState var returningRow: SpaceID?
    @FocusState var customizeFocus: SpaceID?
    /// Each row line's place on the page, and the scroll an opening
    /// row asked for.
    @State var places = SpaceRowPlaces()
    @State var settingsScroll: ShortcutRowScroll?

    var body: some View {
        spaceList
            // On the page, not the row: the dialog must outlive the
            // surface that requested it (#290).
            .confirmationDialog(
                deleteConfirmTitle,
                isPresented: deleteConfirmPresented,
                presenting: pendingDelete
            ) { space in
                deleteConfirmActions(space)
            } message: { _ in
                Text(deleteConfirmMessage)
            }
            .confirmationDialog(
                resetAllConfirmTitle,
                isPresented: resetAllConfirmPresented,
                presenting: pendingResetAll
            ) { space in
                resetAllConfirmActions(space)
            } message: { _ in
                Text(resetAllConfirmMessage)
            }
    }

    private var spaceList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                SettingsPageColumn {
                    spacesSection
                    LineupsCard(model: model, proxy: proxy)
                }
                .reorderList(reorder)
            }
            .scrollPageWidth($pageWidth)
            .legacyScrollerGutter($scrollerBound)
            .task(id: settingsScroll) { await hold(settingsScroll, proxy) }
            .task(id: reorder.dragged) {
                await closeForDrag(of: reorder.dragged, proxy)
            }
        }
        .onChange(of: activeState) { _, now in
            // Deactivating mid-drag abandons the gesture with no
            // onEnded — commit so the list cannot keep showing an
            // unsaved reorder (#299).
            if now != .key { reorder.abandon(to: model) }
        }
    }

    private var spacesSection: some View {
        let columns = rowColumns
        return SettingsSection(SettingsCatalog.spaces.spacesCard) {
            Text(spacesCaption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(fallbackCaption)
                .font(.caption)
                .foregroundStyle(.secondary)
            if model.config.spaces.isEmpty {
                Text(emptyCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(displayedSpaces, id: \.raw) { space in
                spaceRow(space, columns)
            }
            SpaceAddRow(
                spaces: takenSpaces,
                next: model.nextSpaceNumber
            ) {
                model.config.spaces.append($0)
            }
            liveOnlyRows(columns)
            CrossReferenceRow(
                prose: Self.shortcutsProse,
                linkTitle: SettingsDestination.shortcuts.title,
                destination: .shortcuts
            )
        }
    }

    var takenSpaces: [SpaceID] { model.takenSpaceNames }

    private func spaceRow(
        _ space: SpaceID,
        _ columns: SpaceRowColumns
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // The menu is the line's: among the settings a right
            // click would offer to move or delete the Space.
            spaceLine(space, columns)
                .padding(SpaceRowFit.inset)
                .contentShape(Rectangle())
                // One builder, three channels (#845): the context
                // menu is the ONLY site for Move Up/Down/Make
                // Fallback, so a bare channel here was pointer-only
                // for those verbs.
                .rowActions { contextActions(space) }
                .id(Self.line(space))
                .readsRowPlace { places.lines[space] = $0 }
            if model.nav.openSpace == space { spaceSettings(space) }
        }
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(SettingsTheme.sunken)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    SettingsTheme.hairline
                )
        )
        .rowAnchored(Self.anchor(space))
        .reorderLift(space, in: reorder)
    }

    private func spaceLine(
        _ space: SpaceID,
        _ columns: SpaceRowColumns
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: SpaceRowFit.gap) {
                dragHandle(space)
                IconPicker(
                    icon: model.spaceIconBinding(space),
                    preview: .chip,
                    compact: columns.compactIcon
                )
                SpaceNameField(
                    name: space.raw,
                    isAvailable: { !takenSpaces.contains(SpaceID($0)) },
                    onRename: {
                        model.renameSpace(
                            from: space,
                            to: SpaceID($0)
                        )
                    },
                    onNotice: { renameNotices[space] = $0 },
                    width: columns.name
                )
                if !columns.chipsBelow { chips(space) }
                Spacer(minLength: 0)
                SpaceModeMenu(
                    model: model,
                    space: space,
                    width: columns.menu
                )
                // Focused row target for navigation returns
                // (#678 Phase 4, #812).
                .focused($returningRow, equals: space)
                customizeButton(space)
                // Danger zone: set the destructive delete apart
                // so the trash can't be hit reaching for the
                // picker or Customize (#205).
                Divider()
                    .frame(height: 16)
                    .padding(.horizontal, 2)
                deleteButton(space)
            }
            if columns.chipsBelow, !chipLabels(space).isEmpty {
                FlowLayout { chips(space) }.underSpaceName(columns)
            }
            // Under the row, not the field: stacked in the HStack
            // it would pull the field off the row's centre line.
            if let notice = renameNotices[space] {
                SpaceNameNoticeCaption(notice: notice)
            }
        }
    }
}

import KiwiDeskCore
import SwiftUI

/// Look shelf (#1684): bundled and saved shelf designs, applied
/// one-shot like a palette, directly above the palette shelf.
struct LooksShelf: View {
    @ObservedObject var model: SettingsModel
    @State var saveRequest: NameEditRequest?
    @State var renameRequest: NameEditRequest?
    @State var shareRequest: NameEditRequest?
    /// The colours a look click replaced — per mount, never a
    /// stored preference, so the row offers only what this visit
    /// did (`KeepColorsOffer`).
    @State var keepColors: KeepColorsOffer?
    /// Whether the row's own tick made the latest draft write.
    @State var keepColorsWrote = false
    @FocusState var returningTile: String?
    /// Why the last save or import wrote nothing, until the next
    /// one succeeds.
    @State var failure: String?
    /// The look a picture file is dragged over (#3478).
    @State var dropTarget: String?

    private let columns = [
        GridItem(.adaptive(minimum: 132), spacing: 12, alignment: .top)
    ]

    var body: some View {
        ScrollViewReader { proxy in
            section.task(id: copyRename?.id) { await openCopyRename(proxy) }
        }
    }

    private var section: some View {
        SettingsSection(
            SettingsCatalog.colors.looksShelf,
            caption: L(
                "looks.caption",
                "Apply a bundled or saved look — its colors, "
                    + "where the bars sit, KiwiShelf's shape, font "
                    + "and indicators, the focus border's shape and "
                    + "sheen, and the window gaps. A one-time "
                    + "paint, not a live link; what the bars show "
                    + "is never part of a look. Its gaps move your "
                    + "windows once you save. A look you saved also "
                    + "brings its animations; a bundled one leaves "
                    + "yours as they are."
            )
        ) {
            bundledGroup
            keepColorsRow
            userGroup
            AILookPointer(model: model)
        }
        .onAppear(perform: reload)
        .onChange(of: model.isDirty) { _, dirty in
            guard !dirty else { return }
            keepColors = KeepColorsOffer.afterDraftCleaned(
                keepColors,
                tickWrote: keepColorsWrote
            )
            keepColorsWrote = false
        }
    }

    private var bundledGroup: some View {
        VStack(alignment: .leading, spacing: 8) {
            groupHeader(L("looks.bundled", "Bundled"))
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(model.core.bundledLooks, id: \.name) { look in
                    card(
                        look,
                        pattern: LookPattern(bundled: look),
                        caption: LookDescriptions.caption(for: look.name),
                        badge: AnyView(copyBadge(look)),
                        dropping: dropTarget == look.name,
                        drawing: model.lookCopies.drawing.contains(look.name)
                    )
                    .rowActions { bundledMenu(look) }
                    .dropDestination(for: URL.self) { urls, _ in
                        guard let url = urls.first else { return false }
                        attachWallpaper(at: url, to: look, onCopy: true)
                        return true
                    } isTargeted: { over in
                        dropTargeted(over, look)
                    }
                }
            }
        }
    }

    private var userGroup: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                groupHeader(L("looks.mine", "My looks"))
                Spacer()
                browseButton
                Button {
                    importLook()
                } label: {
                    Label(
                        L("looks.import", "Import…"),
                        systemImage: "square.and.arrow.down"
                    )
                }
                .settingsActionButton()
                .controlSize(.small)
                shareButton
            }
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(model.userLooks, id: \.name) { look in
                    card(
                        look,
                        pattern: nil,
                        caption: look.author.map(LookTile.byline),
                        captionLines: userCaptionLines,
                        badge: AnyView(wallpaperBadge(look)),
                        dropping: dropTarget == look.name
                    )
                    .focused($returningTile, equals: look.name)
                    .rowActions { userMenu(look) }
                    .dropDestination(for: URL.self) { urls, _ in
                        guard let url = urls.first else { return false }
                        attachWallpaper(at: url, to: look)
                        return true
                    } isTargeted: { over in
                        dropTargeted(over, look)
                    }
                }
                addTile
            }
            wallpaperHint
            if let failure {
                Text(failure)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink2)
            }
            if model.userLooks.isEmpty {
                Text(
                    L(
                        "looks.empty_hint",
                        "Save the current look, colors included, "
                            + "and it appears here."
                    )
                )
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink3)
            }
        }
        .padding(.top, SettingsMetrics.shelfGroupGap)
    }

    private func groupHeader(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.semibold))
    }

    /// My looks' one caption reservation: a byline's two lines
    /// while any look carries one, so the line ends level.
    private var userCaptionLines: Int {
        model.userLooks.contains { $0.author != nil }
            ? LookTile.captionRoom : 0
    }

    private func card(
        _ look: ShelfLook,
        pattern: LookPattern?,
        caption: String?,
        captionLines: Int? = nil,
        badge: AnyView? = nil,
        dropping: Bool = false,
        drawing: Bool = false
    ) -> some View {
        LookTile(
            model: model,
            look: look,
            pattern: pattern,
            caption: caption,
            captionLines: captionLines,
            badge: badge,
            dropping: dropping,
            drawing: drawing
        ) {
            apply(look)
        }
        .popover(item: renameBinding(look.name)) { request in
            renamePopover(request)
                .settingsPopoverChrome()
        }
        .popover(item: noticeBinding(look.name)) { notice in
            Text(notice.text)
                .font(.callout)
                .foregroundStyle(SettingsTheme.ink)
                .frame(maxWidth: 280, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12)
                .settingsPopoverChrome()
        }
    }

    /// Paints `look`, its colors included, onto the draft,
    /// remembering colors no saved palette could bring back.
    func apply(_ look: ShelfLook) {
        keepColorsWrote = false
        keepColors = KeepColorsOffer.afterClicking(
            look,
            over: model.config.settings,
            prior: standingKeepColors,
            palettes: model.allPalettes
        )
        model.applyLook(look)
    }

    @ViewBuilder
    private func userMenu(_ look: ShelfLook) -> some View {
        ForEach(ColorsRowOrder.looksContextMenu, id: \.id) { key in
            menuItem(key, look)
        }
    }

    /// A shipped look's menu: the wallpaper items, each saving a copy
    /// that carries the picture (#3925).
    @ViewBuilder
    func bundledMenu(_ look: ShelfLook) -> some View {
        ForEach(ColorsRowOrder.bundledLooksContextMenu, id: \.id) { key in
            menuItem(key, look, divides: false, onCopy: true)
        }
    }

    @ViewBuilder
    func menuItem(
        _ key: SettingKey,
        _ look: ShelfLook,
        divides: Bool = true,
        onCopy: Bool = false
    ) -> some View {
        switch key {
        case .colours(.lookRename):
            Button(L("looks.rename", "Rename…")) {
                renameRequest = NameEditRequest(
                    seed: look.name,
                    subject: look.name
                )
            }
        case .colours(.lookExport):
            Button(L("looks.export", "Export…")) { exportLook(look) }
        case .colours(.lookChooseWallpaper):
            if divides { Divider() }
            Button(
                onCopy
                    ? L(
                        "looks.wallpaper.copy_choose",
                        "Copy with Wallpaper…"
                    )
                    : L("looks.wallpaper.choose", "Choose Wallpaper…")
            ) {
                chooseWallpaper(for: look, onCopy: onCopy)
            }
        case .colours(.lookUseCurrentWallpaper):
            Button(
                onCopy
                    ? L(
                        "looks.wallpaper.copy_current",
                        "Copy with Current Wallpaper"
                    )
                    : L("looks.wallpaper.use_current", "Use Current Wallpaper")
            ) {
                if onCopy {
                    copyWithCurrentWallpaper(look)
                } else {
                    useCurrentWallpaper(for: look)
                }
            }
        case .colours(.lookUseOwnWallpaper):
            Button(
                L(
                    "looks.wallpaper.use_own",
                    "Copy with Look's Own Wallpaper"
                )
            ) {
                copyWithOwnWallpaper(look)
            }
            .disabled(model.lookCopies.drawing.contains(look.name))
        case .colours(.lookRemoveWallpaper):
            Button(L("looks.wallpaper.remove", "Remove Wallpaper")) {
                removeWallpaper(from: look)
            }
            .disabled(look.wallpaper == nil)
        case .colours(.lookDelete):
            Divider()
            Button(L("looks.delete", "Delete"), role: .destructive) {
                deleteLook(look.name)
            }
        default:
            let _ = assertionFailure("unrendered look menu key: \(key.id)")
            EmptyView()
        }
    }

    /// Trailing "+" tile saving the current look.
    private var addTile: some View {
        DashedActionTile(
            systemImage: "plus",
            label: saveCurrentLabel,
            captionLines: userCaptionLines
        ) {
            saveRequest = NameEditRequest(seed: nextUserName())
        }
        .popover(item: $saveRequest) { request in
            savePopover(request)
                .settingsPopoverChrome()
        }
    }

    private var saveCurrentLabel: String {
        L("looks.save_current", "Save current look as…")
    }
}

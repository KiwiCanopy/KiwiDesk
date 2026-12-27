import KiwiDeskCore
import SwiftUI

/// The Color palette drawer in Colors & glass (#375, #678, #4152 ▸
/// lane 4), shut on every visit, its summary the applied palette.
struct PaletteShelf: View {
    @ObservedObject var model: SettingsModel
    /// The model's copy (#805) — the shelf holds none of its own.
    var userPalettes: [ColorPalette] { model.userPalettes }
    /// Presentations for save and rename popovers (#843).
    @State var saveRequest: NameEditRequest?
    @State var renameRequest: NameEditRequest?
    /// Why the last palette action did nothing (#4387).
    @State var failure: String?
    /// Focus target after tile deletion (#816).
    @FocusState var returningTile: String?

    var core: KiwiCore { model.core }

    /// Staged config colors extracted once per redraw (#843).
    private var liveColors: [String: String] {
        ColorPaletteKeys.extract(from: model.config.settings)
    }

    private let columns = [
        GridItem(.adaptive(minimum: 132), spacing: 12, alignment: .top)
    ]

    var body: some View {
        let live = liveColors
        SettingsDisclosure(
            SettingsCatalog.colors.paletteShelf,
            summary: Self.summary(model.allPalettes, live: live)
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text(
                    L(
                        "palettes.caption",
                        "Apply a bundled or saved set of colors to the "
                            + "App Bar, Space Bar, borders, and drag "
                            + "visuals — a one-time paint, not a live "
                            + "link."
                    )
                )
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink3)
                .fixedSize(horizontal: false, vertical: true)
                bundledGroup(live)
                userGroup(live)
            }
        }
        .onAppear(perform: reload)
    }

    /// The palette whose colours the draft wears, by name.
    static func summary(
        _ palettes: [ColorPalette],
        live: [String: String]
    ) -> String {
        palettes.first { $0.isApplied(matching: live) }?.name
            ?? L("palettes.summary.custom", "Custom colors")
    }

    private func bundledGroup(
        _ live: [String: String]
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // The Glow link draws only while Glow is off, so its search
            // hit lands on the heading, which always draws.
            groupHeader(L("palettes.bundled", "Bundled"))
                .searchAnchored(
                    SettingsCatalog.colors.paletteShelf.children.neonGlow
                )
            LazyVGrid(
                columns: columns,
                alignment: .leading,
                spacing: 12
            ) {
                ForEach(core.bundledPalettes, id: \.name) { palette in
                    if palette.name == PaletteCatalog.neonName
                        && !model.config.settings.borderStyle.glow
                    {
                        // Links to Glow setting without mutating state (#578).
                        VStack(alignment: .leading, spacing: 4) {
                            chip(palette, builtin: true, live: live)
                            neonGlowLink
                        }
                    } else {
                        chip(palette, builtin: true, live: live)
                    }
                }
            }
        }
    }

    private func userGroup(
        _ live: [String: String]
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                groupHeader(L("palettes.mine", "My palettes"))
                    .searchAnchored(
                        SettingsCatalog.colors.paletteShelf.children.rename
                    )
                    .searchAnchored(
                        SettingsCatalog.colors.paletteShelf.children.export
                    )
                    .searchAnchored(
                        SettingsCatalog.colors.paletteShelf.children.delete
                    )
                Spacer()
                Button {
                    importPalette()
                } label: {
                    Label(
                        L("palettes.import", "Import…"),
                        systemImage: "square.and.arrow.down"
                    )
                }
                .settingsActionButton()
                .controlSize(.small)
                .searchAnchored(
                    SettingsCatalog.colors.paletteShelf.children.importPalette
                )
            }
            LazyVGrid(
                columns: columns,
                alignment: .leading,
                spacing: 12
            ) {
                ForEach(userPalettes, id: \.name) { palette in
                    chip(palette, builtin: false, live: live)
                        .focused($returningTile, equals: palette.name)
                        // Context actions on the tile (#678, #816, #845).
                        .rowActions { userMenu(palette) }
                }
                addTile
            }
            // An open name popover says it itself.
            if let failure, saveRequest == nil, renameRequest == nil {
                Text(failure)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink2)
            }
            if userPalettes.isEmpty {
                // Explains what user palettes are for (#678).
                Text(
                    L(
                        "palettes.empty_hint",
                        "The palettes above paint KiwiDesk in one "
                            + "click. Save colors of your own and "
                            + "they appear here."
                    )
                )
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink3)
            }
        }
        .padding(.top, SettingsMetrics.shelfGroupGap)
        .onChange(of: failure) { _, reason in
            guard let reason else { return }
            AccessibilityNotification.Announcement(reason).post()
        }
    }

    /// Reveals the Focus-border card where Glow lives.
    private var neonGlowLink: some View {
        Button {
            model.land(
                on: SettingsAnchor(
                    destination: .gapsAndBorders,
                    anchor: SettingsCatalog.gapsAndBorders
                        .focusBorder.id
                )
            )
        } label: {
            Text(L("palettes.neon_glow_hint", "Pair with Glow"))
                .font(.caption2)
        }
        .buttonStyle(.link)
        .controlSize(.small)
    }

    private func groupHeader(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.semibold))
    }

    /// Palette tile; applied state is computed live (#757).
    private func chip(
        _ palette: ColorPalette,
        builtin: Bool,
        live: [String: String]
    ) -> some View {
        let applied = palette.isApplied(matching: live)
        return Button {
            model.applyPalette(palette)
        } label: {
            PaletteTile(
                name: palette.name,
                caption: builtin
                    ? L("palettes.builtin", "Built-in") : nil,
                isApplied: applied
            ) {
                PaletteSceneThumbnail(
                    palette: palette,
                    // The drawer's ground is the tile's usual one.
                    ground: SettingsTheme.card,
                    drawsBorder: model.config.settings.kiwishelf.border,
                    drawsSheen: model.config.settings.borderStyle.sheen
                )
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(applied ? [.isSelected] : [])
        .popover(item: renameBinding(palette.name)) { request in
            renamePopover(request)
                .settingsPopoverChrome()
        }
    }

    /// Per-palette context menu (#678).
    @ViewBuilder
    private func userMenu(_ palette: ColorPalette) -> some View {
        ForEach(
            ColorsRowOrder.palettesContextMenu,
            id: \.id
        ) { key in
            menuItem(key, palette)
        }
    }

    @ViewBuilder
    private func menuItem(
        _ key: SettingKey,
        _ palette: ColorPalette
    ) -> some View {
        switch key {
        case .colours(.paletteRename):
            Button(L("palettes.rename", "Rename…")) {
                failure = nil
                renameRequest = NameEditRequest(
                    seed: palette.name,
                    subject: palette.name
                )
            }
        case .colours(.paletteExport):
            Button(L("palettes.export", "Export…")) {
                exportPalette(palette)
            }
        case .colours(.paletteDelete):
            Divider()
            Button(
                L("palettes.delete", "Delete"),
                role: .destructive
            ) {
                deletePalette(palette.name)
            }
        default:
            let _ = assertionFailure(
                "unrendered palette menu key: \(key.id)"
            )
            EmptyView()
        }
    }

    /// Trailing "+" tile saving current colors as a user palette.
    private var addTile: some View {
        DashedActionTile(
            systemImage: "plus",
            label: saveCurrentLabel,
            ground: SettingsTheme.card
        ) {
            failure = nil
            saveRequest = NameEditRequest(seed: nextUserName())
        }
        .searchAnchored(
            SettingsCatalog.colors.paletteShelf.children.saveCurrent
        )
        .popover(item: $saveRequest) { request in
            savePopover(request)
                .settingsPopoverChrome()
        }
    }

    private var saveCurrentLabel: String {
        L("palettes.save_current", "Save current colors as…")
    }
}

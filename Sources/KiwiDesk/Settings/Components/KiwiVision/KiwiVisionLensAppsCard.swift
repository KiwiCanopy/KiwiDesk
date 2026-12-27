import KiwiDeskCore
import SwiftUI

/// A lens's Apps card (#2103 rulings 29, 31, 32, 51): the member
/// apps, each with its Auto-open checkbox (#3122) and "All windows"
/// or "Windows titled…" through the shared title editor, and "Add
/// an app…" through the one app picker.
struct KiwiVisionLensAppsCard: View {
    @ObservedObject var model: SettingsModel
    let lens: VisionLens
    @State private var rowWidth: CGFloat?
    /// Each row's checkbox and menu as drawn, by app.
    @State private var controlWidths: [String: CGFloat] = [:]
    @State private var trashWidth: CGFloat?

    var body: some View {
        SettingsSection(
            KiwiVisionLensWords.appsTitle,
            caption: KiwiVisionLensWords.appsCaption(lens.name),
            help: KiwiVisionLensWords.appsHelp
        ) {
            VStack(alignment: .leading, spacing: 6) {
                if lens.apps.isEmpty {
                    Text(KiwiVisionLensWords.appsEmpty(lens.name))
                        .font(.caption)
                        .foregroundStyle(SettingsTheme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(lens.apps, id: \.self) { app in
                    row(app)
                    Divider()
                }
                addButton
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                rowWidth = $0
            }
        }
    }

    @ViewBuilder private func row(_ app: String) -> some View {
        let titled = lens.titles[app] != nil
        if controlsBelow {
            VStack(alignment: .leading, spacing: 4) {
                AppPickerRowLabel(key: app)
                controls(app, titled: titled)
                    .padding(.leading, LensAppRowFit.nameInset)
            }
        } else {
            HStack(spacing: LensAppRowFit.gap) {
                AppPickerRowLabel(key: app)
                Spacer(minLength: 0)
                controls(app, titled: titled)
            }
        }
        if let block = lens.autoOpenBlock(app) {
            NeedsCaption(text: KiwiVisionLensAutoOpenWords.blocked(block))
                .padding(.leading, LensAppRowFit.nameInset)
        }
        if titled {
            WindowTitleEditor(
                model: model,
                patterns: titles(of: app),
                app: app,
                caption: (lens.titles[app] ?? []).isEmpty
                    ? KiwiVisionLensWords.titledEmptyCaption
                    : KiwiVisionLensWords.titledCaption
            ) { _ in EmptyView() }
            .padding(.leading, LensAppRowFit.nameInset)
        }
    }

    /// One decision for the card's rows (`LensAppRowFit`).
    private var controlsBelow: Bool {
        LensAppRowFit(
            names: lens.apps.map(
                KeybindingCatalog.displayName(forBundleID:)
            )
        )
        .stacks(
            in: rowWidth,
            controls: lens.apps.compactMap { controlWidths[$0] }.max(),
            trash: trashWidth
        )
    }

    /// The row's controls: the trash keeps the trailing edge in both
    /// places, and the widths are read without the room before it.
    func controls(_ app: String, titled: Bool) -> some View {
        HStack(spacing: LensAppRowFit.gap) {
            HStack(spacing: LensAppRowFit.gap) {
                KiwiVisionLensAutoOpenToggle(lens: lens, app: app) { on in
                    update { $0.setOpensApp(app, on) }
                }
                scopeMenu(app, titled: titled)
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                controlWidths[app] = $0
            }
            AppRuleDeleteButton(help: KiwiVisionLensWords.removeApp) { _ in
                update { $0.removeApp(app) }
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                trashWidth = $0
            }
            .frame(
                maxWidth: controlsBelow ? .infinity : nil,
                alignment: .trailing
            )
        }
    }

    private func scopeMenu(_ app: String, titled: Bool) -> some View {
        let value =
            titled
            ? KiwiVisionLensWords.titledWindows
            : KiwiVisionLensWords.allWindows
        return Picker(
            KiwiVisionLensWords.windowsLabel,
            selection: Binding(
                get: { titled },
                set: { on in update { $0.titles[app] = on ? [] : nil } }
            )
        ) {
            Text(KiwiVisionLensWords.allWindows).tag(false)
            Text(KiwiVisionLensWords.titledWindows).tag(true)
        }
        .pickerStyle(.menu)
        .neutralMenuLabel()
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel(KiwiVisionLensWords.windowsLabel)
        .accessibilityValue(value)
    }

    private func titles(of app: String) -> Binding<[String]> {
        Binding(
            get: { lens.titles[app] ?? [] },
            set: { patterns in update { $0.titles[app] = patterns } }
        )
    }

    private var addButton: some View {
        AppPickerButton(
            placeholder: KiwiVisionLensWords.addApp,
            selection: nil,
            onPick: { add($0.bundleID) },
            escapeLabel: L("shortcuts.other_ellipsis", "Other…"),
            onEscape: {
                if let app = AppBundlePanel.pick() { add(app.bundleID) }
            },
            exclude: Set(lens.apps),
            openApps: { model.core.openApps(beneathNormal: false) }
        )
        .fixedSize()
        .accessibilityLabel(KiwiVisionLensWords.appsTitle)
        .accessibilityValue(KiwiVisionLensWords.addApp)
    }

    private func add(_ key: String) {
        update {
            $0.apps = AppWideSettings.neverDimmedEntries($0.apps + [key])
        }
    }

    private func update(_ change: (inout VisionLens) -> Void) {
        model.updateLens(lens.name, change)
    }
}

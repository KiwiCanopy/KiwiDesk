import KiwiDeskCore
import SwiftUI

/// A lens's own values for the Default cards (#2103 rulings
/// 23, 29, 46): Dim and blur, Stays clear, Maximize (#3064) and
/// System appearance, one override checkbox per ROW — a lens often
/// changes the dim and keeps the blur. An unchecked row reads
/// "follows Default · <value>"; checking it seeds the lens with that
/// value. A lens's fade is the global one's, Lua-only on a lens
/// (#3246). Its cards are the page column's own children.
struct KiwiVisionLensOverrides: View {
    @ObservedObject var model: SettingsModel
    let lens: VisionLens
    @Environment(\.accessibilityReduceTransparency)
    private var reduceTransparency

    private var plain: AppWideSettings { model.appWide }
    private var defaultName: String { KiwiVisionLensWords.defaultName }

    @ViewBuilder var body: some View {
        // The form's caption, above all four cards (#3176).
        Text(KiwiVisionLensWords.followsCaption)
            .font(.caption)
            .foregroundStyle(SettingsTheme.ink3)
        SettingsSection(SettingsCatalog.kiwiVision.levelsCard.text) {
            KiwiVisionPicture(model: model)
            VStack(alignment: .leading, spacing: 4) {
                dimRow
                blurRow
            }
        }
        SettingsSection(SettingsCatalog.kiwiVision.clearCard.text) {
            VStack(alignment: .leading, spacing: 4) {
                toggleRow(
                    SettingsCatalog.kiwiVision.clearApp.text,
                    \.clearApp,
                    plain.visionClearApp,
                    help: KiwiVisionClearCard.appHelp
                )
                toggleRow(
                    SettingsCatalog.kiwiVision.clearWallpaper.text,
                    \.clearWallpaper,
                    plain.visionClearWallpaper,
                    help: KiwiVisionClearCard.wallpaperHelp
                )
            }
        }
        SettingsSection(SettingsCatalog.kiwiVision.fillCard.text) {
            VStack(alignment: .leading, spacing: 4) {
                maximizeRow
                // The checked row's own fill; an unchecked one
                // follows Default, whose page names it (#3161).
                if let fill = lens.overrides.maximize {
                    KiwiVisionMaximizeSummary(model: model, fill: fill)
                }
            }
        }
        SettingsSection(
            SettingsCatalog.kiwiVision.appearanceCard.text
        ) {
            appearanceRow
        }
    }

    private func override<V>(
        _ path: WritableKeyPath<VisionLens.Overrides, V?>
    ) -> Binding<V?> {
        Binding(
            get: { lens.overrides[keyPath: path] },
            set: { value in
                model.updateLens(lens.name) {
                    $0.overrides[keyPath: path] = value
                }
            }
        )
    }

    private var dimRow: some View {
        let value = override(\.dim)
        let label = SettingsCatalog.kiwiVision.dim.text
        return OverrideChrome(
            isOn: overrideToggle(value, global: plain.visionDim),
            inherited: (label, Self.percent(plain.visionDim)),
            inheritsName: defaultName
        ) {
            SettingsRowShape(controlTrails: true) {
                SettingsRowLabel(label: label, help: nil)
            } control: {
                StepperRow(
                    label: label,
                    value: Binding(
                        get: { Int((value.wrappedValue ?? 0).rounded()) },
                        set: { value.wrappedValue = Double($0) }
                    ),
                    in: KiwiVisionLevelsCard.dimRange,
                    step: 5,
                    suffix: "%",
                    labelHidden: true
                )
            }
        }
    }

    /// Greyed while macOS stops every blur, its override checkbox
    /// live and its reason outside the grey (#527).
    @ViewBuilder private var blurRow: some View {
        toggleRow(
            SettingsCatalog.kiwiVision.blur.text,
            \.blur,
            plain.visionBlur,
            help: KiwiVisionLevelsCard.blurHelp,
            stopped: reduceTransparency
        )
        if reduceTransparency { KiwiVisionCopy.blurStopped }
    }

    private var maximizeRow: some View {
        let value = override(\.maximize)
        let label = SettingsCatalog.kiwiVision.focusedFill.text
        let global = plain.visionMaximize
        let current = value.wrappedValue ?? global
        return OverrideChrome(
            isOn: overrideToggle(value, global: global),
            inherited: (label, KiwiVisionMaximizeRow.title(global)),
            help: KiwiVisionMaximizeRow.help,
            subject: label,
            inheritsName: defaultName
        ) {
            DropdownRow(
                label: label,
                spokenValue: KiwiVisionMaximizeRow.title(current),
                help: nil
            ) {
                Picker(
                    label,
                    selection: Binding(
                        get: { current },
                        set: { value.wrappedValue = $0 }
                    )
                ) {
                    ForEach(KiwiVisionMaximizeRow.order, id: \.self) {
                        Text(KiwiVisionMaximizeRow.title($0)).tag($0)
                    }
                }
            }
        }
    }

    private func toggleRow(
        _ label: String,
        _ path: WritableKeyPath<VisionLens.Overrides, Bool?>,
        _ global: Bool,
        help: String,
        stopped: Bool = false
    ) -> some View {
        let value = override(path)
        return OverrideChrome(
            isOn: overrideToggle(value, global: global),
            inherited: (label, Self.onOff(global)),
            help: help,
            subject: label,
            inheritsName: defaultName
        ) {
            ToggleRow(
                label: label,
                isOn: Binding(
                    get: { value.wrappedValue ?? global },
                    set: { value.wrappedValue = $0 }
                )
            )
            .modifier(GreyOut(active: stopped))
        }
    }

    private var appearanceRow: some View {
        let value = override(\.appearance)
        let label = SettingsCatalog.kiwiVision.appearance.text
        let current = value.wrappedValue ?? plain.visionAppearance
        return OverrideChrome(
            isOn: overrideToggle(value, global: plain.visionAppearance),
            inherited: (
                label, KiwiVisionAppearanceCard.title(plain.visionAppearance)
            ),
            help: KiwiVisionAppearanceCard.help,
            subject: label,
            inheritsName: defaultName
        ) {
            DropdownRow(
                label: label,
                spokenValue: KiwiVisionAppearanceCard.title(current),
                help: nil
            ) {
                Picker(
                    label,
                    selection: Binding(
                        get: { current },
                        set: { value.wrappedValue = $0 }
                    )
                ) {
                    Text(KiwiVisionAppearanceCard.title(.unchanged))
                        .tag(VisionAppearance.unchanged)
                    Divider()
                    ForEach(KiwiVisionAppearanceCard.switching, id: \.self) {
                        Text(KiwiVisionAppearanceCard.title($0)).tag($0)
                    }
                }
            }
        }
    }

    static func percent(_ dim: Double) -> String {
        L("kiwivision.lens.value.percent", "%1$d %%", Int(dim.rounded()))
    }

    static func onOff(_ on: Bool) -> String {
        on ? KiwiVisionLensWords.on : KiwiVisionLensWords.off
    }
}

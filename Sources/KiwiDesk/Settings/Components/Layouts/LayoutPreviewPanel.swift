import KiwiDeskCore
import SwiftUI

/// The picked layout drawn live from the draft, with a slider for its
/// window count (#678): a drawer at the head of the layout's card,
/// shut until the user opens it (owner, 2026-12-25, #4152 ▸ lane 7).
/// The drawing keeps a screen's shape at every width; the words beside
/// it take the rest.
struct LayoutPreviewPanel: View {
    @ObservedObject var model: SettingsModel
    let mode: LayoutMode

    /// Around the drawing on its plate, and between plate and words.
    static let platePadding: CGFloat = 6
    static let gap: CGFloat = 12

    var body: some View {
        SettingsDisclosure(
            SettingsCatalog.layoutDefaults.livePreview,
            chrome: .attached,
            isExpanded: Binding(
                get: { model.layoutPreviewOpen },
                set: { model.setLayoutPreviewOpen($0) }
            ),
            scrollHoisted: true
        ) {
            HStack(alignment: .top, spacing: Self.gap) {
                picture
                VStack(alignment: .leading, spacing: 6) {
                    countControl
                    Text(drawing.caption)
                        .font(.caption)
                        .foregroundStyle(SettingsTheme.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        // The drawing's label says it (#812).
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var drawing: LayoutSchematicView {
        LayoutSchematicView(
            mode: mode,
            settings: model.config.settings,
            windows: shownWindows,
            scale: .panel
        )
    }

    private var picture: some View {
        drawing
            .frame(
                width: SchematicScale.panel.width,
                height: SchematicScale.panel.height
            )
            .padding(Self.platePadding)
            .deskPlate(
                model.config.settings,
                in: RoundedRectangle(
                    cornerRadius: SettingsTheme.panelPlateRadius
                )
            )
    }

    /// Hoisted slider range (`LayoutSchematic.windowCountRange`, `gui.md`).
    private var countRange: ClosedRange<Double> {
        let band = LayoutSchematic.windowCountRange(for: mode)
        return Double(band.lowerBound)...Double(band.upperBound)
    }

    /// The count inside this mode's band (#1389).
    var shownWindows: Int {
        LayoutSchematic.windowCount(
            model.nav.layoutPreviewWindows,
            for: mode
        )
    }

    /// The label stands over its slider: beside the drawing neither
    /// has the label column's width.
    private var countControl: some View {
        let control =
            SettingsCatalog.layoutDefaults.livePreview.children.windowCount
        return VStack(alignment: .leading, spacing: 2) {
            // Drawn, not spoken: the slider carries the name.
            Text(control.text)
                .accessibilityHidden(true)
            HStack(spacing: 8) {
                SettingsSlider(
                    value: Binding(
                        get: { Double(shownWindows) },
                        set: {
                            model.nav.layoutPreviewWindows =
                                Int($0.rounded())
                        }
                    ),
                    range: countRange,
                    step: 1,
                    label: control.text,
                    spokenValue: "\(shownWindows)"
                )
                .frame(maxWidth: .infinity)
                Text("\(shownWindows)")
                    .frame(minWidth: 20, alignment: .trailing)
                    .foregroundStyle(SettingsTheme.ink2)
                    .font(.body.monospacedDigit())
                    .settingsReadout()
            }
        }
        .searchAnchored(
            SettingsCatalog.layoutDefaults.livePreview.children.windowCount
        )
    }
}

import KiwiDeskCore
import SwiftUI

/// Editor view for focus border settings (#278, #678 Phase 3, #754).
struct FocusBorderEditor: View {
    @ObservedObject var model: SettingsModel

    private var style: Binding<BorderStyle> {
        $model.config.settings.borderStyle
    }

    private var gates: GapsBordersGates {
        GapsBordersGates(settings: model.config.settings)
    }

    /// Block gate for entire card when focus border is disabled (#678).
    private var blockReason: GapsBordersGates.InertReason? {
        gates.containerReason(for: .focusBorder)
    }

    private var blockHelp: String {
        blockReason.map(GapsBordersGateHelp.sentence) ?? ""
    }

    /// Glow size row gate when glow effect is disabled.
    private var glowSizeReason: GapsBordersGates.InertReason? {
        gates.inertReason(for: .borders(.borderGlowSize))
    }

    /// The auto toggle greys with the slider it governs (#1377).
    private var glowAutoReason: GapsBordersGates.InertReason? {
        gates.inertReason(for: .borders(.borderGlowSizeAuto))
    }

    var body: some View {
        BehaviourCard(
            SettingsCatalog.gapsAndBorders.focusBorder,
            symbol: "rectangle.inset.filled",
            summary: L(
                "border.caption",
                "Outlines the focused window so it stands out "
                    + "in a gapped layout."
            ),
            isOn: style.enabled,
            row: .init(
                drawer: SettingsCatalog.gapsAndBorders.focusBorderOptions,
                summary: optionsSummary.text,
                holdsNothing: optionsSummary.holdsNothing,
                offReason: blockReason.map(GapsBordersGateHelp.sentence)
            )
        ) {
            controls.modifier(
                GreyOut(active: blockReason != nil, help: blockHelp)
            )
        }
    }

    private var optionsSummary: (text: String, holdsNothing: Bool) {
        Self.optionsSummary(
            glow: style.wrappedValue.glow,
            unfocused: style.wrappedValue.unfocusedEnabled
        )
    }

    /// What the shut options row says of its two switches (#1028),
    /// and whether that says nothing is set (#4152).
    static func optionsSummary(
        glow: Bool,
        unfocused: Bool
    ) -> (text: String, holdsNothing: Bool) {
        switch (glow, unfocused) {
        case (true, true):
            return (
                L("border.options.glow_unfocused", "Glow, unfocused"),
                false
            )
        case (true, false):
            return (L("border.options.glow", "Glow"), false)
        case (false, true):
            return (L("border.options.unfocused", "Unfocused"), false)
        case (false, false):
            return (L("border.options.off", "Off"), true)
        }
    }

    @ViewBuilder private var controls: some View {
        // A noun phrase like its true siblings (Width, Corners),
        // NOT the "Show X" family — that family gates an element,
        // this toggles a trait (#358); and the verb form was
        // ambiguous in German ("Leuchten anzeigen" reads as "show
        // lamps"). ui-designer verdict 2026-07-26.
        Toggle(
            L("border.glow", "Glow effect"),
            isOn: style.glow
        )
        .accessibilityLabel(
            L(
                "border.glow.a11y",
                "Soft glow around the focus border"
            )
        )
        .searchAnchored(
            SettingsCatalog.gapsAndBorders.focusBorderOptions.children
                .glow
        )
        // Glow effect is the pair's parent; Auto's own well then
        // greys only (#4152 ▸ Ruling 11).
        DependentWell(
            greyed: glowAutoReason != nil,
            help: glowAutoReason.map(GapsBordersGateHelp.sentence) ?? ""
        ) {
            AutoGatedGroup(
                title: L("border.glow_size.auto", "Auto glow size"),
                isOn: AutoSentinel.binding(
                    style.glowSize,
                    // Auto is the width-scaled formula's 0 sentinel
                    // (#551); take over from where auto left off — a
                    // fixed restore snapped the ring visibly at
                    // non-default widths.
                    restore: BorderStyle.glowBlur(
                        for: style.wrappedValue.clampedWidth
                    ).rounded()
                ),
                gatedIsInert: glowSizeReason != nil ? true : nil,
                gatedHelp:
                    glowSizeReason
                    .map(GapsBordersGateHelp.sentence) ?? ""
            ) {
                PtSlider(
                    label: L("border.glow_size", "Glow size"),
                    value: style.glowSize,
                    range: 1...20,
                    autoAtZero: true
                )
                .searchAnchored(
                    SettingsCatalog.gapsAndBorders.focusBorderOptions.children
                        .glowSize
                )
            }
            .searchAnchored(
                SettingsCatalog.gapsAndBorders.focusBorderOptions.children
                    .glowSizeAuto
            )
        }
        Divider()
        Toggle(
            L(
                "border.unfocused_enabled",
                "Show border on unfocused windows"
            ),
            isOn: style.unfocusedEnabled
        )
        .searchAnchored(
            SettingsCatalog.gapsAndBorders.focusBorderOptions.children
                .unfocused
        )
    }
}

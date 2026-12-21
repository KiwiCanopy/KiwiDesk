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
        // The options row's `?` is the gate's live anchor while
        // the border is off (#527): the help inside the greyed
        // drawer is dead.
        BehaviourCard(
            SettingsCatalog.gapsAndBorders.focusBorder,
            symbol: "rectangle.inset.filled",
            summary: L(
                "border.caption",
                "Outlines the focused window so it stands out "
                    + "in a gapped layout."
            ),
            isOn: style.enabled
        ) {
            SettingsDisclosure(
                SettingsCatalog.gapsAndBorders.focusBorderOptions,
                chrome: .behaviour,
                summary: optionsSummary
            ) {
                controls.modifier(
                    GreyOut(active: blockReason != nil, help: blockHelp)
                )
            } accessory: {
                if let help = blockReason.map(GapsBordersGateHelp.sentence) {
                    HelpButton(
                        explanation: help,
                        subject: SettingsCatalog.gapsAndBorders
                            .focusBorderOptions.control.text
                    )
                }
            }
        }
    }

    private var optionsSummary: String {
        Self.optionsSummary(
            glow: style.wrappedValue.glow,
            unfocused: style.wrappedValue.unfocusedEnabled
        )
    }

    /// What the shut options row says of its two switches (#1028).
    static func optionsSummary(glow: Bool, unfocused: Bool) -> String {
        switch (glow, unfocused) {
        case (true, true):
            return L("border.options.glow_unfocused", "Glow, unfocused")
        case (true, false):
            return L("border.options.glow", "Glow")
        case (false, true):
            return L("border.options.unfocused", "Unfocused")
        case (false, false):
            return L("border.options.off", "Off")
        }
    }

    @ViewBuilder private var controls: some View {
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
        Divider()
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
    }
}

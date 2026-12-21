import KiwiDeskCore
import SwiftUI

/// The Finish group (#3514): the Fill with "Tint KiwiHub and
/// plates" in its well, which need no glass, then the one Liquid
/// Glass switch over both bars and KiwiHub (#1307) with the "Fill
/// fade" in its well (#2569, #2593, #4152 ▸ Ruling 11), and the
/// sheen's own row last, outside any well (#1644); the Fill, the
/// tint row and the sheen alone show below macOS 26. The open
/// group of Colors & glass (#2389).
struct GlassCard: View {
    @ObservedObject var model: SettingsModel
    /// The same OS value the glass surfaces read live (#1374);
    /// here it greys the switch with its reason (#1418) and
    /// moves no stored value.
    @Environment(\.accessibilityReduceTransparency)
    private var reduceTransparency

    private var agreement: LiquidGlassAgreement {
        LiquidGlassAgreement(settings: model.config.settings)
    }

    var body: some View {
        SettingsSection(
            SettingsCatalog.colors.liquidGlassGroup,
            subsection: true,
            plated: false
        ) {
            // The grey is per row, honoring the census's
            // exemption: the sheen is not glass and never greys
            // (#1644) — parallel `GreyOut`s, never nested
            // (gui.md).
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Self.rows, id: \.id) { key in
                    if !Self.sitsInWell(key) {
                        if key.isColourRow {
                            // The Fill: a colour row, outside the
                            // Reduce-transparency grey (it tints
                            // the bars without glass too).
                            ColorsAndGlassRows(model: model, keys: [key])
                        } else {
                            row(key).modifier(GreyOut(active: greyed(key)))
                        }
                        reasonCaption(for: key)
                        if Self.showsSystemPointer(key) {
                            GlassSystemPointer()
                        }
                        well(under: key)
                    }
                }
            }
        }
    }

    /// The card's rows as this Mac draws them: the switch is
    /// hidden below macOS 26, never greyed — an OS-capability gate
    /// is an absence (#390), which the census records in the HIDES
    /// group — while the sheen, which is not glass, stays (#1644).
    static var rows: [SettingKey] {
        ColorsRowOrder.glassRows.filter {
            !$0.placement.hiddenWithoutGlass
        }
    }

    /// Whether `key` greys: under Reduce transparency unless the
    /// census exempts it, for a Fill with no colour, or with the
    /// switch off.
    private func greyed(_ key: SettingKey) -> Bool {
        (reduceTransparency && !key.placement.exemptFromContainerGate)
            || (Self.followsTheFill(key) && !shelf.hasFill)
            || (Self.followsTheSwitch(key) && switchOff)
    }

    /// The row whose well `key` sits in (#4152 ▸ Ruling 11): the
    /// setting directly above it that it depends on. The Fill's
    /// second follower, the fade, sits under the switch instead
    /// and names the Fill in a caption.
    static func wellParent(_ key: SettingKey) -> SettingKey? {
        switch key {
        case .kiwishelf(.tintHubAndPlates): .kiwishelf(.fillColor)
        case .kiwishelf(.fillFade): .colours(.liquidGlassMaster)
        default: nil
        }
    }

    /// Whether `key` is drawn in its parent's well rather than at
    /// the top level: only while that parent is drawn on this Mac.
    static func sitsInWell(_ key: SettingKey) -> Bool {
        wellParent(key).map(rows.contains) ?? false
    }

    /// The rows in `parent`'s well, in census order.
    static func wellRows(under parent: SettingKey) -> [SettingKey] {
        rows.filter { wellParent($0) == parent }
    }

    /// Whether `parent` leaves its whole well idle: a Fill with no
    /// colour, or the switch off or greyed.
    private func leavesWellIdle(_ parent: SettingKey) -> Bool {
        switch parent {
        case .kiwishelf(.fillColor): !shelf.hasFill
        case .colours(.liquidGlassMaster): switchOff || greyed(parent)
        default: false
        }
    }

    /// The well under `parent`, each row greyed alone by any second
    /// setting it waits on, which its caption names.
    @ViewBuilder private func well(under parent: SettingKey) -> some View {
        let keys = Self.wellRows(under: parent)
        if !keys.isEmpty {
            DependentWell(greyed: leavesWellIdle(parent)) {
                ForEach(keys, id: \.id) { key in
                    row(key).modifier(GreyOut(active: greyed(key)))
                    if let needs = Self.needsCaption(
                        for: key,
                        hasFill: shelf.hasFill
                    ) {
                        NeedsCaption(text: needs)
                    }
                }
            }
        }
    }

    /// The caption a row in a well takes while the Fill, which is
    /// not its well's parent, leaves it idle.
    static func needsCaption(
        for key: SettingKey,
        hasFill: Bool
    ) -> String? {
        guard followsTheFill(key),
            wellParent(key) != .kiwishelf(.fillColor),
            !hasFill
        else { return nil }
        return needsFill
    }

    /// "Needs a Fill color", the Fill named by its key.
    static var needsFill: String {
        L(
            "kiwishelf.needs_fill_color",
            "Needs a %1$@ color",
            L("kiwishelf.color.fill", "Fill")
        )
    }

    /// The rows a Fill with no colour leaves idle (#2569 ▸ "No
    /// Colour").
    static func followsTheFill(_ key: SettingKey) -> Bool {
        key == .kiwishelf(.tintHubAndPlates) || key == .kiwishelf(.fillFade)
    }

    /// The row the switch gates too: the fade is glass's alone,
    /// while the panels wear the Fill over their material (#2569 ▸
    /// amendment).
    static func followsTheSwitch(_ key: SettingKey) -> Bool {
        key == .kiwishelf(.fillFade)
    }

    private var switchOff: Bool { !model.liquidGlassMaster.wrappedValue }

    private var shelf: KiwiShelf { model.config.settings.kiwishelf }

    /// Under the switch: what the glass covers, and the
    /// Reduce-transparency reason, outside that grey so it survives
    /// the dim (#527) — never on the header, which would claim them
    /// for the Fill and the sheen (#3514). The Fill's grey needs
    /// none: its rows sit in the same group (#2593).
    @ViewBuilder private func reasonCaption(
        for key: SettingKey
    ) -> some View {
        if key == .colours(.liquidGlassMaster) {
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
            if reduceTransparency {
                Text(reduceTransparencyHelp)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Whether `key`'s row carries the pointer to macOS's Liquid
    /// Glass slider: the switch alone, wherever glass is drawn;
    /// live under Reduce transparency, which the slider can turn
    /// off (Apple's own Appearance copy).
    static func showsSystemPointer(_ key: SettingKey) -> Bool {
        AppBarStyle.glassAvailable && key == .colours(.liquidGlassMaster)
    }

    @ViewBuilder private func row(_ key: SettingKey) -> some View {
        switch key {
        case .colours(.liquidGlassMaster):
            ToggleRow(
                label: Self.title,
                isOn: model.liquidGlassMaster,
                help: agreement.differ ? differHelp : baseHelp
            )
        case .kiwishelf(.tintHubAndPlates):
            ToggleRow(
                label: Self.tintLabel,
                isOn: $model.config.settings.kiwishelf.tintHubAndPlates,
                help: L(
                    "kiwishelf.tint_hub_and_plates.help",
                    "%1$@, the plates a Space, Desktop or layout "
                        + "switch shows and the drag ghost wear the "
                        + "bars' %2$@ and colors. Off, they keep the "
                        + "system appearance.",
                    JumpScope.panelName,
                    L("kiwishelf.color.fill", "Fill")
                )
            )
        case .kiwishelf(.fillFade):
            FillFadeRow(fade: $model.config.settings.kiwishelf.fillFade)
        case .colours(.borderSheen):
            SheenRow(strength: $model.config.settings.borderStyle.sheen)
        default:
            let _ = assertionFailure(
                "unrendered Glass census key: \(key.id)"
            )
            EmptyView()
        }
    }

    /// Quotes Apple's own control (config-vocabulary.md) so the
    /// user can find the row.
    private var reduceTransparencyHelp: String {
        L(
            "colors.liquid_glass.reduce_transparency.help",
            "System Settings ▸ Accessibility ▸ Display ▸ Reduce "
                + "transparency is on, so the glass stays off "
                + "regardless of this setting."
        )
    }

    /// The master row's label: the product name, while the group
    /// is titled Finish (#3514).
    static var title: String {
        L("colors.liquid_glass", "Liquid Glass")
    }

    /// The Tint switch's label, KiwiHub named by its key (#2265).
    static var tintLabel: String {
        L(
            "kiwishelf.tint_hub_and_plates",
            "Tint %1$@ and plates",
            JumpScope.panelName
        )
    }

    private var caption: String {
        L(
            "colors.glass.caption",
            "A translucent material over both bars, %1$@, the "
                + "drag ghost, the sticky mark and the plates a "
                + "Space switch slides.",
            JumpScope.panelName
        )
    }

    /// The material's NAME is deliberately absent from both help
    /// strings: the card's title carries it directly above.
    /// KiwiHub is named by its key (#818, #2265).
    private var baseHelp: String {
        L(
            "colors.liquid_glass.help",
            "Lays macOS's translucent material over the Space "
                + "Bar, the App Bar, %2$@, the drag ghost, the "
                + "sticky mark and the plates a Space switch "
                + "slides. KiwiShelf's %1$@ color tints the bars, "
                + "fading from their screen edge as far as "
                + "\u{201C}%3$@\u{201D} sets; with "
                + "\u{201C}%4$@\u{201D} on, it tints %2$@, the "
                + "plates and the drag ghost too. The sticky mark "
                + "takes its own color.",
            L("kiwishelf.color.fill", "Fill"),
            JumpScope.panelName,
            L("kiwishelf.fill_fade", "Fill fade"),
            Self.tintLabel
        )
    }

    /// Owed only while the surfaces disagree, which only Lua or an
    /// imported profile can produce: a boolean cannot show "some
    /// of them", so this sentence carries what the switch cannot,
    /// and both read the ONE `LiquidGlassAgreement`.
    private var differHelp: String {
        L(
            "colors.liquid_glass.differ.help",
            "These surfaces are set differently right now. "
                + "Turning this on switches it on for all of "
                + "them."
        )
    }
}

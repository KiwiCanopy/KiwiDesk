import KiwiDeskCore
import SwiftUI

/// A Space's own gaps (#1775): one override for the whole value,
/// prefilled from the general choice when checked, edited by the
/// Outer and Inner groups Gaps & Borders draws (#4608). Per-edge
/// values stay Lua's (`set_gap_override`) and read "mixed".
struct OverrideGapsRow: View {
    @Binding var value: GapSetting?
    let global: GapSetting
    /// The Space's saved gaps, for a box checked again.
    let saved: GapSetting?
    let style: BorderStyle
    /// False while the whole row is greyed with its own reason.
    var captions = true

    var body: some View {
        OverrideChrome(
            isOn: overrideToggle($value, global: global),
            inherited: (Self.label, Self.summary(global, style: style)),
            stacks: true,
            help: GapsBordersGateHelp.followingGaps,
            subject: Self.label,
            inheritsName: SettingsDestination.gapsAndBorders.title
        ) {
            // The checkbox beside this line covers both groups.
            VStack(alignment: .leading, spacing: Self.groupSpacing) {
                SettingsRowLabel(
                    label: Self.label,
                    help: GapsBordersGateHelp.followingGaps
                )
                ForEach(GapGroup.allCases, id: \.self) { group in
                    GapGroupRows(
                        group: group,
                        setting: overrideValue($value, global: global),
                        saved: saved,
                        style: style,
                        stacks: true,
                        besideBorder: false,
                        captions: captions
                    ) {}
                }
                if captions, !style.enabled { borderLink }
            }
        }
    }

    /// Sets a group apart from the next: the row's plate is the well,
    /// so neither draws one.
    private static let groupSpacing: CGFloat = 14

    /// The border's switch is on another page, so the wait is a link.
    private var borderLink: some View {
        CrossReferenceRow(
            prose: Self.borderProse,
            linkTitle: SettingsDestination.gapsAndBorders.title,
            destination: .gapsAndBorders
        )
    }

    /// Names the choice: a slider above it works without the border.
    static var borderProse: String {
        L(
            "space_override.gaps.border_link",
            "“%1$@” works when the focus border is on in %2$@.",
            GapsBordersGateHelp.borderWidth,
            CrossReferenceRow.linkSlot
        )
    }

    static var label: String { L("gaps.title", "Gaps") }

    /// The inheriting row's value: what the Space gets, in points.
    static func summary(
        _ setting: GapSetting,
        style: BorderStyle
    ) -> String {
        let gaps = setting.resolved(by: style)
        func readout(_ group: GapGroup) -> String {
            GapsMasterRow.readout(
                gaps.shown(group),
                mixed: setting.differs(group)
            )
        }
        return L(
            "space_override.gaps.value",
            "outer %1$@, inner %2$@",
            readout(.outer),
            readout(.inner)
        )
    }
}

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
            inheritsName: SettingsDestination.gapsAndBorders.title
        ) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(GapGroup.allCases, id: \.self) { group in
                    GapGroupRows(
                        group: group,
                        setting: overrideValue($value, global: global),
                        saved: saved,
                        style: style,
                        stacks: true,
                        captions: captions
                    ) {}
                }
            }
        }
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

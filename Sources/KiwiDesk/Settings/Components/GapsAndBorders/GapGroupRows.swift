import KiwiDeskCore
import SwiftUI

/// One gap group (#4608): its "Focus border width" checkbox, and the
/// slider in the well beneath, greyed on the result while the box is
/// checked. Gaps & Borders and a Space's own gaps both draw it;
/// `details` is the drawer of single edges, which opens either way.
struct GapGroupRows<Details: View>: View {
    let group: GapGroup
    @Binding var setting: GapSetting
    /// The saved choice, for a box checked again.
    let saved: GapSetting?
    let style: BorderStyle
    /// Under its label, as `GapsMasterRow.stacks`.
    var stacks = false
    /// False on another page than the border's switch, which then links
    /// there once for both groups and leaves the search anchor alone.
    var besideBorder = true
    /// False where a grey around the group names its own wait.
    var captions = true
    @ViewBuilder let details: Details

    private var follows: Bool { setting.follows(group) }

    private var borderReason: GapsBordersGates.InertReason? {
        GapsBordersGates.gapBorderReason(
            for: group,
            in: setting,
            style: style
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(group.border.text, isOn: isFollowing)
                .modifier(
                    GreyOut(
                        active: borderReason != nil,
                        help:
                            borderReason
                            .map(GapsBordersGateHelp.sentence) ?? ""
                    )
                )
                .searchAnchored(
                    optional: besideBorder ? group.border : nil
                )
            if captions { NeedsCaption(text: caption) }
            DependentWell(greyed: false) {
                GapsMasterRow(
                    label: group.label,
                    value: setting.resolved(by: style).shown(group),
                    mixed: setting.differs(group),
                    stacks: stacks,
                    set: { setting.set(group, to: $0) }
                )
                .modifier(GreyOut(active: follows))
                details
            }
        }
    }

    private var isFollowing: Binding<Bool> {
        Binding(
            get: { follows },
            set: {
                setting.follow(group, $0, style: style, saved: saved)
            }
        )
    }

    /// What the box says of a border that is off: a checked one why
    /// the gap is 0 pt, an unchecked one what it waits on.
    private var caption: String? {
        if let borderReason {
            return besideBorder
                ? GapsBordersGateHelp.needs(for: borderReason) : nil
        }
        guard follows, !style.enabled else { return nil }
        return GapsBordersGateHelp.gapsWithoutBorder
    }
}

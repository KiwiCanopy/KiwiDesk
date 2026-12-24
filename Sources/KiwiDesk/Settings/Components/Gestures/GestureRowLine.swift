import SwiftUI

/// One line of a gesture card (#4152 ▸ lane 5): a gesture, an axis
/// or a direction on the card's columns. The action takes what the
/// others leave and is cut at its tail there.
struct GestureRowLine<
    Gutter: View,
    Lead: View,
    Action: View,
    Trailing: View
>: View {
    @ViewBuilder let gutter: Gutter
    @ViewBuilder let lead: Lead
    @ViewBuilder let action: Action
    /// The profile button's column, the keys and the trash.
    @ViewBuilder let trailing: Trailing
    @Environment(\.gestureColumns) private var columns

    var body: some View {
        HStack(spacing: GestureListRow.rowGap) {
            HStack(spacing: GestureListRow.columnGap) {
                ZStack { gutter }
                    .frame(width: GestureListRow.disclosureWidth)
                lead.frame(width: columns.lead, alignment: .leading)
            }
            action.frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The profile button's column, held empty where a row has none.
struct GestureReachColumn<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.gestureColumns) private var columns

    var body: some View {
        if columns.reach > 0 {
            ZStack(alignment: .leading) {
                Color.clear.frame(height: 1)
                content
            }
            .frame(width: columns.reach)
        }
    }
}

/// An arrow and its name in the lead, the arrow under the gesture's
/// symbol; the name only where the card draws words.
struct GestureArrowLead<Arrow: View>: View {
    let name: String
    @ViewBuilder let arrow: Arrow
    @Environment(\.gestureColumns) private var columns

    var body: some View {
        HStack(spacing: GestureListRow.columnGap) {
            arrow
                .foregroundStyle(SettingsTheme.ink2)
                .frame(width: GestureIcon.width)
                .accessibilityHidden(true)
            if columns.word != nil {
                Text(name).lineLimit(1)
            }
        }
        .contentShape(Rectangle())
        .help(name)
    }
}

/// The up/down chevrons of the card's plain pop-ups.
struct GesturePopUpChevrons: View {
    var body: some View {
        Image(systemName: "chevron.up.chevron.down")
            .font(.caption2)
            .foregroundStyle(SettingsTheme.ink2)
            .frame(width: GestureRowColumns.chevrons)
            .accessibilityHidden(true)
    }
}

extension View {
    /// A plain pop-up in a gesture row: no box, the hover plate
    /// around it without moving the columns.
    func gesturePopUpHover() -> some View {
        menuTriggerHover().padding(-2)
    }
}

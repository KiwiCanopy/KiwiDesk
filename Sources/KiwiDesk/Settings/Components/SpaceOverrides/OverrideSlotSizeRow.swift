import KiwiDeskCore
import SwiftUI

/// Override row pair for scrolling slot size settings (#239, #290, #291).
struct OverrideSlotSizeRow: View {
    @ObservedObject var model: SettingsModel
    /// Resolved scroll orientation, so the value row reads
    /// "Column width" / "Row height" off the effective axis (#239).
    let isVertical: Bool
    /// The space edited, whose own screen bounds the count
    /// stepper's ▲ (#1382).
    let space: SpaceID
    @Binding var value: ScrollSize?
    /// Resolved value shown while unchecked and seeded on check,
    /// so checking never jumps.
    let global: ScrollSize

    private var label: String {
        SettingsValueReadout.layoutSlotLabel(vertical: isVertical)
    }

    var body: some View {
        OverrideChrome(
            isOn: overrideToggle($value, global: global),
            inherited: (
                label,
                unbroken(
                    SettingsValueReadout.layoutSlotValue(
                        global,
                        vertical: isVertical
                    )
                )
            ),
            stacks: true,
            help: LayoutHelp.slotSize,
            subject: label
        ) {
            // Tighter than the ~8pt gap between separate override
            // rows: proximity alone reads the unit + value pair as
            // one decision, so no drawn box is needed (design
            // consult).
            VStack(alignment: .leading, spacing: 6) {
                SlotSizeRows(
                    model: model,
                    size: overrideValue($value, global: global),
                    isVertical: isVertical,
                    part: .both,
                    space: space,
                    // Dropdown, not segments: matches the other
                    // override rows on this narrow surface (#291
                    // compact-surface exception).
                    unitStyle: .menu,
                    help: LayoutHelp.slotSize
                )
            }
        }
    }
}

import KiwiDeskCore
import SwiftUI

/// The Desktops card's Screen count menu (#3644 ruling 6): one
/// count's bindings at a time, the connected count by default,
/// drawn only where there are two counts to choose between.
extension DesktopsGroup {
    var countChoices: [Int] {
        ProfilesFamilyRows.countChoices(
            counts,
            connected: model.displays.count
        )
    }

    var shownCount: Int? {
        ProfilesFamilyRows.shownCount(
            picked: pickedCount,
            choices: countChoices
        )
    }

    /// The menu's row, shown only with two or more choices.
    @ViewBuilder var countMenu: some View {
        if countChoices.count > 1, let shown = shownCount {
            let label = L("desktops.screen_count", "Screen count")
            DropdownRow(label: label, spokenValue: countTitle(shown)) {
                Picker(
                    label,
                    selection: Binding(
                        get: { shown },
                        set: { pickedCount = $0 }
                    )
                ) {
                    ForEach(countChoices, id: \.self) { count in
                        Text(countTitle(count)).tag(count)
                    }
                }
            }
        }
    }

    /// "For your N screens" for the connected count, else
    /// "For N screens".
    func countTitle(_ count: Int) -> String {
        let connected = model.displays.count
        if count == connected, !counts.displaysUnknown {
            return count == 1
                ? L("presets.for_your.one", "For your 1 screen")
                : L(
                    "presets.for_your.many",
                    "For your %1$d screens",
                    count
                )
        }
        return count == 1
            ? L("desktops.for_count.one", "For 1 screen")
            : L("desktops.for_count.many", "For %1$d screens", count)
    }
}

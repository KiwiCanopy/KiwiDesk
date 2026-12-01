import KiwiDeskCore
import SwiftUI

/// The Desktops card's Screen count menu (#3644 ruling 6): one
/// count's bindings at a time, the connected count by default,
/// drawn only where there are two counts to choose between.
extension DesktopsGroup {
    var countChoices: [Int] {
        ProfilesFamilyRows.countChoices(counts)
    }

    var shownCount: Int? {
        ProfilesFamilyRows.shownCount(
            picked: pickedCount,
            choices: countChoices
        )
    }

    /// The menu's row, shown only with two or more choices. It
    /// writes nothing, so it stays live on an inert card. The pop-up
    /// is as wide as its widest choice, so a pick never moves it
    /// (#3769). Real pop-ups measure it: a `Text` misses the chrome.
    @ViewBuilder var countMenu: some View {
        if !desktopRows.isEmpty, countChoices.count > 1,
            let shown = shownCount
        {
            let label = L("desktops.screen_count", "Screen count")
            DropdownRow(label: label, spokenValue: countTitle(shown)) {
                ZStack {
                    ForEach(countChoices, id: \.self) {
                        countPicker(label, .constant($0)).hidden()
                    }
                }
                .accessibilityHidden(true)
                .overlay(alignment: .leading) {
                    countPicker(
                        label,
                        Binding(
                            get: { shown },
                            // The connected count is no pick: the
                            // card follows a screen change while it
                            // shows.
                            set: {
                                pickedCount =
                                    $0 == countChoices.first ? nil : $0
                            }
                        )
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func countPicker(
        _ label: String,
        _ selection: Binding<Int>
    ) -> some View {
        Picker(label, selection: selection) {
            ForEach(countChoices, id: \.self) { count in
                Text(countTitle(count)).tag(count)
            }
        }
    }

    /// "For your N screens" for the connected count, else
    /// "For N screens".
    func countTitle(_ count: Int) -> String {
        if count == counts.connected {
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

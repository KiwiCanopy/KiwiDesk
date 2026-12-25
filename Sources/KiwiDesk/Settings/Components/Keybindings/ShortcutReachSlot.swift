import KiwiDeskCore
import SwiftUI

/// The profile button's place in a Shortcuts row (#4152 ▸ lane 5b):
/// held empty by a row without a key, so recording one never moves
/// or re-wraps the row's name. Where no page sets a width the
/// button draws at its own.
struct ShortcutReachSlot<Reach: View>: View {
    @ViewBuilder let reach: Reach
    @Environment(\.shortcutReachWidth) private var width

    var body: some View {
        if let width {
            if width > 0 {
                ZStack(alignment: .leading) {
                    Color.clear.frame(height: 1)
                    reach
                }
                .frame(width: width)
            }
        } else {
            reach
        }
    }
}

private struct ShortcutReachWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    /// The profile button's column on the Shortcuts page, 0 where
    /// the page offers no profiles; nil off the page.
    var shortcutReachWidth: CGFloat? {
        get { self[ShortcutReachWidthKey.self] }
        set { self[ShortcutReachWidthKey.self] = newValue }
    }
}

extension SettingsModel {
    /// One width for the page's rows on `layer`, wider while any of
    /// them wears its ⚠, so the buttons stand in one column. A setting
    /// row with a profile button joins `settings`
    /// (`ShortcutsFilterDrawnTests` ▸ `columnReadsEverySetting`).
    func shortcutReachWidth(layer: String) -> CGFloat {
        guard offersReachColumn, encodedReach != nil else { return 0 }
        if let width = encodedCache?.shortcutWidths[layer] { return width }
        let bindings =
            config.layers.first { $0.name == layer }?.bindings ?? []
        let settings: [RuleReachReading?] = [
            wrapReach(), historyReach(), cycleReach(), tilingStartReach(),
            tilingOffHidesReach(RuleReachTable<Bool>.offHidesBordersKey),
            tilingOffHidesReach(RuleReachTable<Bool>.offHidesBarsKey),
        ]
        let width = GestureRowColumns.reach(
            settings
                + bindings.lazy.map {
                    KeyReachColumn.reading(
                        model: self,
                        layer: layer,
                        binding: $0
                    )
                }
        )
        encodedCache?.shortcutWidths[layer] = width
        return width
    }
}

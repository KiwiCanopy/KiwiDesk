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
    /// them wears its ⚠, so the buttons stand in one column.
    func shortcutReachWidth(layer: String) -> CGFloat {
        guard offersReachColumn else { return 0 }
        let bindings =
            config.layers.first { $0.name == layer }?.bindings ?? []
        let settings = [
            wrapReach(), historyReach(), cycleReach(), tilingStartReach(),
            tilingOffHidesReach(RuleReachTable<Bool>.offHidesBordersKey),
            tilingOffHidesReach(RuleReachTable<Bool>.offHidesBarsKey),
        ]
        let warned =
            settings.contains { Self.wearsWarning($0) }
            || bindings.contains {
                Self.wearsWarning(
                    KeyReachColumn.reading(
                        model: self,
                        layer: layer,
                        binding: $0
                    )
                )
            }
        return warned
            ? GestureRowColumns.reachWarned : GestureRowColumns.reachIcon
    }

    private static func wearsWarning(_ reading: RuleReachReading?) -> Bool {
        reading.flatMap(RuleReachWords.differing) != nil
    }
}

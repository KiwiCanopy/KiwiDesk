import KiwiDeskCore
import SwiftUI

/// Which of the card's rows sit in which well (#4152 ▸ Ruling 11),
/// and the caption a row there takes for a second wait.
extension GlassCard {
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

    /// The caption a row in a well takes while the Fill, which is
    /// not its well's parent, leaves it idle; nil while the well
    /// itself is idle, so one wait is named at a time.
    static func needsCaption(
        for key: SettingKey,
        hasFill: Bool,
        wellIdle: Bool
    ) -> String? {
        guard !wellIdle, followsTheFill(key),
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
}

import KiwiDeskCore
import SwiftUI

/// The card's group headings, and the caption a row in one of its
/// wells takes for a second wait (#4152 ▸ Rulings 11 and 13).
extension GlassCard {
    /// Whether the groups are titled: only where two of them hold a
    /// well, so below macOS 26 the Fill's stands untitled.
    static func titles(_ groups: [SettingWellGroup]) -> Bool {
        groups.filter { !$0.well.isEmpty }.count >= 2
    }

    /// The title over a group, nil for a row that stands alone.
    static func title(of group: SettingWellGroup) -> String? {
        switch group.head {
        case .kiwishelf(.fillColor): L("kiwishelf.color.fill", "Fill")
        case .colours(.liquidGlassMaster):
            L("colors.glass.heading", "Glass")
        default: nil
        }
    }

    /// The rule parting the Fill from what follows it, and the
    /// group's title.
    @ViewBuilder func heading(of group: SettingWellGroup) -> some View {
        let groups = SettingWells.groups(Self.rows)
        let follows = groups.count > 1 && group == groups[1]
        if follows { Divider().padding(.top, 6) }
        if Self.titles(groups), let title = Self.title(of: group) {
            SettingsGroupHeading(title: title, followsGroup: follows)
        }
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
            key.placement.wellParent != .kiwishelf(.fillColor),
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

import CoreGraphics
import Foundation
import KiwiDeskCore

/// Formats changed settings keys into diff rows for draft
/// review (`SettingsDraftDiff` stays the attribution authority;
/// #678 turn 9). Totality is guarded, not promised: every census
/// key naming a model path must produce a row for a differing
/// pair or sit in `noReadout` with its reason —
/// `SettingsValueReadoutTests` reds the key landing in neither,
/// and a NEW instanced key joins that suite's battery in the
/// same change.
@MainActor
enum SettingsValueReadout {
    /// Returns diff rows describing changes between clean and draft configs.
    static func rows(
        for key: SettingKey,
        old: GuiConfig,
        new: GuiConfig,
        screenOrder: ScreenOrder? = nil,
        baseScreenOrder: ScreenOrder? = nil,
        lineupRenames: RenameLog<String> = RenameLog(),
        spaceRenames: [SpaceID: SpaceID] = [:],
        held: HeldChords = HeldChords()
    ) -> [SettingsDiffRow] {
        switch key {
        case .appBar(let k):
            return appBarRows(k, old: old, new: new)
        case .appRules(let k):
            return appRulesRows(k, old: old, new: new)
        case .behaviour(let k):
            return behaviourRows(k, old: old, new: new)
        case .borders(let k):
            return bordersRows(k, old: old, new: new)
        case .colours(let k):
            return coloursRows(k, old: old, new: new)
        case .gaps(let k):
            return gapsRows(k, old: old, new: new)
        case .general(let k):
            return generalRows(k, old: old, new: new)
        case .kiwishelf(let k):
            return kiwishelfRows(k, old: old, new: new, order: screenOrder)
        case .layout(let k):
            return layoutRows(k, old: old, new: new)
        case .layoutAppBar(let k):
            return layoutAppBarRows(k, old: old, new: new)
        case .ai:
            // Copy buttons only — nothing in the draft.
            return []
        case .clipboard:
            // This Mac's own file, written at once (#4167).
            return []
        case .desktopOverview, .spaceOverview:
            // App-wide, written at once (#4460, #4528).
            return []
        case .kiwiVision:
            // App-wide rows write at once; the lens page's draft
            // narrates through `lensDiffRows` (#2103).
            return []
        case .macChecklist:
            // Read from macOS or the user's own tick — never a
            // draft leaf, so nothing to narrate.
            return []
        case .screens(let k):
            return screensRows(
                k,
                old: old,
                new: new,
                orders: (baseScreenOrder ?? screenOrder, screenOrder)
            )
        case .profiles(let k):
            return profilesRows(k, old: old, new: new)
        case .shortcuts(let k):
            return shortcutsRows(k, old: old, new: new, held: held)
        case .spaceBar(let k):
            return spaceBarRows(k, old: old, new: new)
        case .spaces(let k):
            return k == .lineups
                ? lineupRows(key, old: old, new: new, renamed: lineupRenames)
                : spacesRows(k, old: old, new: new, renamed: spaceRenames)
        }
    }

    /// Census keys exempt from diff narration (`SettingsValueReadoutTests`).
    static let noReadout: Set<SettingKey> = [
        // The count stepper writes the slot leaf the value row
        // narrates once (#1382, ruled: no diff row).
        .layout(.scrollingSlotSizeCount)
    ]
}

// MARK: - Shared value formatting

extension SettingsValueReadout {
    /// Formats point value string (e.g. "8 pt").
    static func points(_ value: CGFloat) -> String {
        L("diff.value.points", "%1$@ pt", trimmed(value))
    }

    /// Formats a length on the trackpad (e.g. "10 mm").
    static func millimetres(_ value: Double) -> String {
        L("diff.value.millimetres", "%1$@ mm", trimmed(value))
    }

    /// Formats a minimum window size (e.g. "300 × 240 pt").
    static func minSize(_ size: MinSize) -> String {
        L(
            "diff.value.min_size",
            "%1$@ × %2$@ pt",
            trimmed(size.width),
            trimmed(size.height)
        )
    }

    /// Formats millisecond duration string (e.g. "150 ms").
    static func milliseconds(_ value: Double) -> String {
        L("diff.value.milliseconds", "%1$@ ms", trimmed(value))
    }

    /// Formats a percentage — the ONE percent formatter (#1382),
    /// the wire's own spelling (`ScrollSize.percentString`), so
    /// the card's readout, the spoken value, `RatioRow`, the diff
    /// pill and a value typed into Lua agree on "33.33%".
    static func percent(_ fraction: Double) -> String {
        L("diff.value.percent", "%1$@%%", percentDigits(fraction))
    }

    /// The digits of `percent`, for a caller that carries its own
    /// unit frame.
    static func percentDigits(_ fraction: Double) -> String {
        String(ScrollSize.percentString(fraction).dropLast())
    }

    /// Formats hex color string with leading `#`.
    static func hexDisplay(_ hex: String) -> String {
        let digits =
            hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        return "#" + digits.uppercased()
    }

    /// Formats points with `0` as "Automatic" (#551).
    static func autoPoints(_ value: CGFloat) -> String {
        value == 0
            ? L("settings.readout.auto", "Automatic")
            : points(value)
    }

    /// Formats boolean toggle state.
    static func onOff(_ value: Bool) -> String {
        value
            ? L("diff.value.on", "On")
            : L("diff.value.off", "Off")
    }

    /// Strips trailing `.0` on numbers.
    static func trimmed(_ value: CGFloat) -> String {
        trimmed(Double(value))
    }

    static func trimmed(_ value: Double) -> String {
        if value.rounded() == value {
            return String(Int(value))
        }
        return String(format: "%.2f", value)
    }

    /// Formats label for an instanced row (e.g. "Monocle · thickness").
    static func instanceLabel(
        _ base: String,
        _ instance: String
    ) -> String {
        L(
            "diff.label.instance",
            "%1$@ · %2$@",
            base,
            instance
        )
    }

    /// Placeholder for unset value.
    static var unset: String {
        L("diff.value.unset", "—")
    }

    static var addedNote: String {
        L("diff.note.added", "Added")
    }
    static var removedNote: String {
        L("diff.note.removed", "Removed")
    }
    static var editedNote: String {
        L("diff.note.edited", "Edited")
    }

    /// Resolves human-readable label for key (`SettingsCensusLabel`).
    static func label(for key: SettingKey) -> String {
        SettingsCensusLabel.label(for: key) ?? key.id
    }
}

import Foundation
import KiwiDeskCore

/// Data representation of a shortcut reference row (`ComboSymbols`).
struct ShortcutRow: Identifiable {
    let id: String
    let label: String
    let combo: String
    var icon: ShortcutGlyph? = nil
    var bundleID: String? = nil
    /// App Font ligature name overriding bundle icon (#294).
    var glyph: String? = nil
    /// Draws KiwiDesk's own app icon — its Open Settings row
    /// (#2246).
    var ownApp = false
    /// Draws the pocket mark — the Pocket rows (#2446, #2675).
    var pocketMark = false
    var monospaced: Bool = false
    /// Trailing disclosure mark for a row that opens more keys — a
    /// key sequence's branch (#3162). Not a badge for an action: a
    /// row says its action in its title (#3448, #94).
    var accessoryIcon: String? = nil
    var accessoryHelp: String = ""
    /// The app's name on every row built from an app binding — a
    /// launch key or a Pocket key — which it sorts and finds its App
    /// Font glyph by (#3448); nil on other rows, which use `label`.
    var appName: String? = nil
    /// Why the action cannot run for a reason the user's Mac owns:
    /// a Desktop whose screen is detached, a macOS that moves no
    /// window between Desktops (#3931); nil where it can. The
    /// panel DIMS such a row rather than dropping it — the combo
    /// is still registered and blocks that chord, and hiding it
    /// breaks "no bound shortcut is ever invisible". NOT the
    /// Inactive band's case: an inactive Space shortcut still
    /// fires and recreates its Space; only Mission Control makes
    /// a Desktop (`NavCommand.unavailable`).
    var gap: ShortcutGap? = nil
    var unavailable: Bool { gap != nil }
    /// Where the row acts right now, drawn after its name
    /// (`NavCommand.detail`, #2792).
    var detail: String? = nil
    /// What the overview's fold reads off a row that may join
    /// others (#2312); nil for one that never folds.
    var fold: ShortcutFold.Tag? = nil
    /// A folded row's members, each with its own chord: a search
    /// that names one opens the fold to it (#2312).
    var members: [ShortcutRow] = []
    /// The label VoiceOver reads where the drawn one abbreviates,
    /// a folded range read as "1 to 3".
    var spokenLabel: String? = nil
    /// The chord VoiceOver reads where the drawn one is a key
    /// sequence's path (#1871); nil reads the drawn chord.
    var spokenCombo: String? = nil
    /// A key sequence row's names along its path — the leader's,
    /// then each branch's (#1871): search finds the row by them too.
    var pathNames: [String] = []
    /// The name along the path a search matched, which the row draws
    /// as "in …"; nil where the row's own name matched.
    var matchedPathName: String? = nil
    /// The gestures running this row's action, most specific first:
    /// the row draws the first and counts the rest as "+N" (#1873).
    var gestures: [ShortcutGestureBadge] = []

    /// The chord as VoiceOver reads it, each run of a side in words.
    @MainActor var spokenChord: String {
        spokenCombo ?? SidedChordWords.label(combo)
    }

    /// The chord's hover text: a path in key words, a chord's sides.
    @MainActor var spokenHelp: String {
        spokenCombo ?? SidedChordWords.help(combo)
    }
}

/// Named subgroup of shortcut rows in the Controls band.
struct ShortcutSubgroup: Identifiable {
    let title: String
    var rows: [ShortcutRow]
    /// The built-in group a binding's `group` token names (#2544);
    /// nil for a group a binding made of its own.
    var group: ShortcutGroup? = nil
    var id: String { title }
}

/// Read-only shortcut reference representation for a key mode
/// (`docs/user-guide.md`, #820).
struct ShortcutsReference {
    var layerName: String
    var controls: [ShortcutSubgroup]
    /// Inactive space bindings shown under real names (#820).
    var inactive: [ShortcutRow] = []
    /// Rows that cannot run on this Mac now (`ShortcutRow.gap`),
    /// lifted out of their groups to the column's end; Settings
    /// dims the same rows in place, where they stay rebindable.
    var unavailable: [ShortcutRow] = []
    var apps: [ShortcutRow]
    /// The groups bindings make of their own (#2544), after the
    /// built-in ones and before Custom, in first-named order.
    var groups: [ShortcutSubgroup] = []
    var custom: [ShortcutRow]

    /// Whether the reference contains no listable shortcuts.
    var isEmpty: Bool {
        controls.isEmpty && inactive.isEmpty && unavailable.isEmpty
            && apps.isEmpty && groups.isEmpty && custom.isEmpty
    }
}

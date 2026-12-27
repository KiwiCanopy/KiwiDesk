import SwiftUI

/// The window's three buttons as AppKit draws them for the Settings
/// window's style (macOS 27, `SettingsWindowButtonsTests`), from the
/// window's top-leading corner: what the sidebar and Simple's title
/// row clear (#4152).
enum SettingsWindowButtons {
    static let inset = CGPoint(x: 19, y: 19)
    static let extent = CGSize(width: 60, height: 14)
    static var trailing: CGFloat { inset.x + extent.width }
    static var bottom: CGFloat { inset.y + extent.height }
}

/// Shared layout metrics and column width budgets for the Settings window.
enum SettingsMetrics {
    /// Shared leading label column for sliders, pickers, and dropdowns
    /// (#94, #95, #864). Shorten labels rather than widening this number.
    static let labelColumn: CGFloat = 210

    /// Padding of a dependent-row well around its rows (#4152 ▸
    /// Ruling 11). A row in a well reads a label column this much
    /// narrower, so its control stays on the shared axis.
    static let dependentWellInset: CGFloat = 10

    /// Corner radius of a dependent-row well.
    static let dependentWellRadius: CGFloat = 10

    /// Gutter around destination pane scrolling content.
    static let paneInset: CGFloat = 16

    /// Inset of a section's plate around its content.
    static let sectionPlateInset: CGFloat = 12

    /// The floating save pill's gap above the pane's bottom edge.
    static let savePillLift: CGFloat = 22

    /// The width from which a Personal card's rows have room for what
    /// they drop in a narrow one: a binding's Lua beside its title, a
    /// sequence's word beside its count (#4152).
    static let wideRowMinWidth: CGFloat = 540

    /// Room a page ends with while the save pill floats, so its
    /// last row can scroll clear of the pill (#2688): the lift, the
    /// pill's height on two lines, at every width, so no draft changes
    /// a page's length (#4152 ▸ lane 8e), and a row gap.
    @MainActor static let savePillClearance: CGFloat =
        savePillLift + SavePillFit.twoLineHeight + paneInset

    /// Inset between the pane's content and its arrival focus
    /// ring (#996). The ring is the platform's and is drawn at
    /// the pane's bounds, so the pane holds it off its own edges
    /// rather than the ring being restyled.
    static let focusRingInset: CGFloat = 6

    /// The live scene heading Colors & glass (#4152 ▸ Ruling 13).
    static let colorsSceneHeight: CGFloat = 96

    /// Extra room above a shelf's second group (My looks, My
    /// palettes), so groups part wider than a header from its grid.
    static let shelfGroupGap: CGFloat = 12

    /// `OverrideChrome` leading padding and checkbox spacing.
    static let overrideRowInset: CGFloat = 8

    /// Native checkbox width estimate.
    static let checkboxWidth: CGFloat = 18

    /// Gap between a native checkbox and its label.
    static let checkboxLabelGap: CGFloat = 2

    /// Label column inside `OverrideChrome` aligned to the shared axis
    /// (#95): the inherited column less the chrome's own lead, so a
    /// narrowing above it (a well's) still holds.
    static func overrideLabelColumn(in outer: CGFloat) -> CGFloat {
        outer - (2 * overrideRowInset + checkboxWidth)
    }

    /// Destination icon square tile (#678).
    static let sidebarTile: CGFloat = 22

    /// The layout cycle popover's width (#2673): wide enough for
    /// the longest layout name with its handle, box and symbol.
    static let cycleListWidth: CGFloat = 320

    /// The icon slot a Shortcuts setting row reserves so its label
    /// starts where a shortcut row's does (#264, #1655, #453).
    static let shortcutIconSlot: CGFloat = 18
    /// Where text under a Shortcuts row starts: under the row's
    /// title, past the icon slot (#2670).
    static let shortcutTextIndent: CGFloat = shortcutIconSlot + 8
    /// The same on a row led by a compact icon button (#4152).
    static let iconButtonTextIndent: CGFloat = IconPicker.compactSide + 8

    /// Trailing readout of a slider row (#406). Sized for proportional
    /// digits with `monospacedDigit()`.
    static let readoutColumn: CGFloat = 72

    /// Label column of a color row, short so the swatch and hex
    /// field stay close to the name.
    static let colorLabelColumn: CGFloat = 140

    /// Label column for color swatch inside `OverrideChrome` (#2, #135).
    static let overrideColorLabelColumn: CGFloat = 80

    /// Fixed inline hex `TextField` column beside each color swatch:
    /// its "Automatic" and "No Color" whole in every catalog
    /// (`ColorRowFitTests`).
    static let colorHexColumn: CGFloat = 104

    /// Trailing override column in per-space override editor (#678).
    static let overrideStateColumn: CGFloat = 88

    /// The App Rules name column (#1022, #1608): both lists'
    /// values start at one edge, a list's own axis rather than the
    /// shared row label axis. Below the row breakpoint the name
    /// hugs instead.
    static let appRuleNameColumn: CGFloat = 160

    /// A Space row's scope label at most (#3415): the widest bare
    /// scope in any catalog fits whole (`AppRuleScopeWidthTests`),
    /// a longer title is cut in its middle (`MenuTitleFit`).
    static let appRuleScopeLabel: CGFloat = 170
    /// The scope cell's one width: its label plus the menu's own
    /// indicator, so every row's Space column starts at one edge;
    /// `AppRuleScopeCellTests` renders the menu against it.
    static let appRuleScopeColumn: CGFloat =
        appRuleScopeLabel + appRuleScopeChrome
    static let appRuleScopeChrome: CGFloat = 24

    /// The gap between an App Rules row's columns, read by the
    /// rows and by the pattern editor's inset alike.
    static let appRuleColumnSpacing: CGFloat = 8
    /// The least width of a layer's "Applies to" label (#1393), a
    /// longer one (two profile names) growing rather than cut.
    static let ruleReachColumn: CGFloat = 150

    /// The row's app icon, and the widths the pattern editor is
    /// indented by. DERIVED so the editor cannot drift from the
    /// row's value column.
    static let appRuleIconColumn: CGFloat = AppIconCache.side
    static let appRuleIdentityInset: CGFloat =
        appRuleIconColumn + 6
    static let appRuleIdentityColumn: CGFloat =
        appRuleIdentityInset + appRuleNameColumn

    /// What a borderless menu draws before its text: the style's own
    /// 3 pt (measured, macOS 27.3) and `menuTriggerHover`'s chip.
    static let menuTextInset: CGFloat = 3 + menuHoverPadding
    static let menuHoverPadding: CGFloat = 2
}

private struct SettingsLabelColumnKey: EnvironmentKey {
    static let defaultValue: CGFloat =
        SettingsMetrics.labelColumn
}

private struct OverrideLayoutNameKey: EnvironmentKey {
    static let defaultValue = ""
}

extension EnvironmentValues {
    /// Label-column width read by shared settings rows.
    var settingsLabelColumn: CGFloat {
        get { self[SettingsLabelColumnKey.self] }
        set { self[SettingsLabelColumnKey.self] = newValue }
    }

    /// Active layout display name set by `SpaceOverrideRows` (#678).
    var overrideLayoutName: String {
        get { self[OverrideLayoutNameKey.self] }
        set { self[OverrideLayoutNameKey.self] = newValue }
    }
}

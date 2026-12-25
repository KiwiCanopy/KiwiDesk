import KiwiDeskCore
import SwiftUI

/// The app half of an App Rules row — its icon and name — shared
/// by the Space list and the Float list (#1608).
/// Open applications rows wear it too (#2708).
struct AppRuleIdentity: View {
    let app: String
    /// The name to show, where the caller knows it better than
    /// the bundle lookup does. An empty `app` holds a blank icon
    /// slot and needs `name`.
    var name: String?
    /// A Shortcuts row's name wraps in whatever width its key leaves
    /// (#4152), in place of the App Rules column.
    var wraps = false
    /// An app shortcut card's own name column, which gives way
    /// before the row overflows; nil takes the App Rules column.
    var column: CGFloat?

    private var nameColumn: CGFloat {
        column ?? SettingsMetrics.appRuleNameColumn
    }

    var body: some View {
        let shown =
            name
            ?? KeybindingCatalog.displayName(
                forBundleID: app
            )
        HStack(spacing: 6) {
            icon
            if wraps {
                Text(shown)
                    .fontWeight(.medium)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(shown)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    // A column wide, so both lists' values line up.
                    .frame(
                        minWidth: column == nil ? nameColumn : 0,
                        idealWidth: nameColumn,
                        maxWidth: nameColumn,
                        alignment: .leading
                    )
                    // The column truncates a long name.
                    .help(shown)
            }
        }
    }

    /// Decorative: the name beside it is what VoiceOver reads.
    @ViewBuilder private var icon: some View {
        if app.isEmpty {
            Color.clear.frame(
                width: SettingsMetrics.appRuleIconColumn,
                height: SettingsMetrics.appRuleIconColumn
            )
        } else {
            Image(nsImage: AppIconCache.shared.icon(forBundleID: app))
                .resizable()
                .frame(
                    width: SettingsMetrics.appRuleIconColumn,
                    height: SettingsMetrics.appRuleIconColumn
                )
                .accessibilityHidden(true)
        }
    }
}

/// The trash at a rule row's trailing edge. Its help names what
/// the ROW removes, so each list hands its own sentence in. Where
/// other profiles share the rule it asks where the removal goes
/// (#1393): the edited profile, or every profile holding it.
struct AppRuleDeleteButton: View {
    let help: String
    /// The row's checklist, when others share the rule.
    var sharedFrom: RuleReachReading?
    let onDelete: (RuleRemoval) -> Void

    /// The trash column's one width, every form's: a menu pop-up
    /// takes its width from AppKit in a live window, so a hidden
    /// item-less menu standing in for it drew narrower than the
    /// trash beside it (#3062 lane, owner 2026-11-08).
    nonisolated static let columnWidth: CGFloat = 25

    var body: some View {
        face.frame(width: Self.columnWidth)
    }

    /// The trash at its own width, which `columnWidth` holds
    /// (`OpenApplicationsTrashSlotTests`).
    @ViewBuilder var face: some View {
        if let sharedFrom {
            Self.menu(help: help, sharedFrom: sharedFrom, onDelete)
        } else {
            Button {
                onDelete(.everywhere)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .iconButtonAffordance(help)
        }
    }

    /// The trash's width, held empty and unannounced, for a row
    /// with nothing to remove beside rows ending in this trash.
    static var slot: some View {
        Color.clear
            .frame(width: columnWidth, height: 1)
            .accessibilityHidden(true)
    }

    private static func menu(
        help: String,
        sharedFrom: RuleReachReading?,
        _ onDelete: @escaping (RuleRemoval) -> Void
    ) -> some View {
        Menu {
            if let sharedFrom {
                Button(RuleReachWords.removeHere(sharedFrom)) {
                    onDelete(.here)
                }
                Button(RuleReachWords.removeEverywhere(sharedFrom)) {
                    onDelete(.everywhere)
                }
            }
        } label: {
            // The icon ink, which the neutral menu label's own
            // ink would otherwise outrank (#1393). A borderless
            // menu takes its AX title from the label, so the
            // label carries the name, not the symbol's own.
            Label(help, systemImage: "trash")
                .labelStyle(.iconOnly)
                .foregroundStyle(SettingsTheme.ink2)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .neutralMenuLabel()
        .fixedSize()
        .iconHoverChip()
        .help(help)
        .accessibilityLabel(help)
        .accessibilityValue(sharedFrom?.editing ?? "")
    }
}

/// Inline menu label with disclosure chevron
/// (`ProfileEditTargetMenu`), shared by both lists' value menus.
struct AppRuleMenuLabel: View {
    let text: String
    /// Off inside a native `Menu`: AppKit draws its own indicator
    /// there and moves a label's image to the front, so the value
    /// read "⇕ All windows ⌄".
    var chevron = true

    var body: some View {
        HStack(spacing: 4) {
            Text(text)
                .lineLimit(1)
            if chevron {
                // Drawn, not spoken: VoiceOver read the symbol's
                // name, "up and down chevrons", after the value.
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
    }
}

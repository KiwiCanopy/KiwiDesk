import KiwiDeskCore
import SwiftUI

/// App picker for the App Rules row.
///
/// Picking IS the add, unconditionally (#1172). An app that is not
/// listed comes through the file panel, never a typed bundle
/// identifier (#1279). A row cannot be a no-op (#1022), so the
/// `role` is chosen before the app and the pick authors a complete
/// rule.
struct AppSelector: View {
    /// The rule this picker composes.
    enum Role { case space, float, tile }

    let role: Role
    /// Bundle identifier of chosen app (`AppRef`).
    @Binding var name: String
    /// Bundle IDs to omit — the apps the picker's own list
    /// already holds (#1608).
    var exclude: Set<String> = []
    /// The Tile role's list: the apps the guess floated (#2071).
    var guessed: (() -> [GuessedFloatApp])?
    /// Called with the rule key the user committed: a bundle id,
    /// or a process name where the app has none (#3211). The caller
    /// owns normalisation and dedup; this view only says when.
    let onCommit: (String) -> Void
    /// Where given, the picker leads with the open apps (#2297),
    /// one without a bundle id by its process name (#3211),
    /// read from this core.
    var openAppsOf: KiwiCore?

    var body: some View {
        AppPickerButton(
            placeholder: roleLabel,
            selection: name.isEmpty
                ? nil
                : KeybindingCatalog.displayName(
                    forBundleID: name
                ),
            onPick: { app in
                name = app.bundleID
                onCommit(app.bundleID)
            },
            escapeLabel: L(
                "shortcuts.other_ellipsis",
                "Other…"
            ),
            onEscape: {
                if let app = AppBundlePanel.pick() {
                    name = app.bundleID
                    onCommit(app.bundleID)
                }
            },
            exclude: exclude,
            guessed: guessed,
            openApps: openAppsOf.map { core in
                { core.openApps(beneathNormal: false) }
            }
        )
        // Hug the content (no fixed column to align with) instead
        // of filling the row.
        .fixedSize()
        // The picker is the add affordance, so it carries the
        // census's name — and gives back the choice the name
        // replaces, which for this Button is the text drawn
        // inside it.
        .accessibilityLabel(roleLabel)
        .accessibilityValue(
            name.isEmpty
                ? roleLabel
                : KeybindingCatalog.displayName(forBundleID: name)
        )
    }

    /// Drawn as the button's placeholder and spoken as its name,
    /// from one expression — and the census key for this add
    /// action, authored here where the key scanner can see it.
    private var roleLabel: String {
        switch role {
        case .space:
            return L(
                "app_rules.add_space",
                "Open an app in a Space…"
            )
        case .float:
            return L("app_rules.add_float", "Float an app…")
        case .tile:
            return L("app_rules.add_tile", "Tile an app…")
        }
    }
}

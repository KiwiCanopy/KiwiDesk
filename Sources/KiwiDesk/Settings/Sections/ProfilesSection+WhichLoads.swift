import KiwiDeskCore
import SwiftUI

/// Profile resolution readout explaining which profile loads
/// (`KiwiCore.profileVerdict`, `ProfileManager.match`, `gui.md`,
/// #678 turn 13a).
extension ProfilesSection {
    @ViewBuilder var whichProfileLoads: some View {
        SettingsSection(
            SettingsCatalog.profiles.whichProfileLoads,
            help: ladderHelp
        ) {
            Text(rulesSentence)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Text(verdictSentence)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The card is a live DIAGNOSTIC, so its flow line states
    /// only the premise the verdict below is read against
    /// (#1241). The ladder itself is a concept and lives in the
    /// `?` — `ui-patterns.md` ▸ a concept goes in the help. The
    /// old line stated two of the four rungs as if they were
    /// the rule, which is the half-a-rule-stated-confidently
    /// shape `docs/design-decisions.md` rules against.
    private var rulesSentence: String {
        L(
            "profiles.which_loads.rule",
            "KiwiDesk runs one profile across your whole desk."
        )
    }

    /// The whole ladder, numbered in its order (#1609) — this
    /// card's one `?`, beside the status line that names a rung of
    /// it; the flow states only the premise (#1241). The binding
    /// card is named by interpolation, never quoted (#818).
    private var ladderHelp: String {
        L(
            "profiles.which_loads.help",
            "KiwiDesk loads the first of these that applies:\n"
                + "1. A profile bound to the Desktop on your main "
                + "screen for the connected screen setup.\n"
                + "2. A profile bound to that Desktop for all "
                + "screen setups.\n"
                + "3. The profile that holds the connected screen "
                + "setup.\n"
                + "4. This Mac\u{2019}s default profile for this many "
                + "screens.\n"
                + "5. Otherwise KiwiDesk asks which profile to use and "
                + "where its Spaces go. Until you choose, it runs the "
                + "profile you last used with this many screens, else "
                + "the one running now with its Spaces arranged as "
                + "suggested, else the Standard setup. Until you save "
                + "a profile of your own, it doesn\u{2019}t ask: the "
                + "Starter adapts to your screens.\n\n"
                + "Bind profiles to Desktops in %1$@, below. A "
                + "binding counts only for a profile that knows as "
                + "many screens as are connected.",
            L("desktops.title", "Profiles per macOS Desktop")
        )
    }

    /// A verdict's profile as the page names it: a Starter file
    /// reads "the Starter" (split ruling 3).
    private var verdictName: (String) -> String {
        let starters = Set(
            model.profileSummaries.filter(\.isBuiltIn).map(\.name)
        )
        return { name in
            starters.contains(name)
                ? L("profiles.which_loads.the_starter", "the Starter")
                : name
        }
    }

    /// Explains active profile resolution verdict for live monitors
    /// (#36, #96).
    var verdictSentence: String {
        // Count and verdict from ONE snapshot: reading the count
        // live beside a snapshotted verdict lets the sentence name
        // a profile that matched a different display set. The
        // count phrase, never a bare `%1$d screens` — that frame
        // renders "1 screens" and no catalog can repair a frame.
        let resolution = model.profileResolution
        let screens = screensPhrase(resolution.screens)
        let named = verdictName
        switch resolution.verdict {
        case .boundToDesktop(let desktop, let reading):
            // The rung the binding took (#1609): the user set a
            // scope, not a count, so the scope is what it names.
            let name = named(reading.name)
            return reading.setup == nil
                ? L(
                    "profiles.which_loads.bound_all",
                    "Right now: Desktop %1$d → %2$@ (bound for all "
                        + "screen setups).",
                    desktop,
                    name
                )
                : L(
                    "profiles.which_loads.bound_setup",
                    "Right now: Desktop %1$d → %2$@ (bound for this "
                        + "screen setup).",
                    desktop,
                    name
                )
        case .exactMonitors(let name):
            return L(
                "profiles.which_loads.holds",
                "Right now: %1$@ → %2$@ (it holds this screen "
                    + "setup).",
                screens,
                named(name)
            )
        case .countDefault(let name):
            return L(
                "profiles.which_loads.count_default",
                "Right now: %1$@ → %2$@ (this Mac\u{2019}s default "
                    + "for this many screens).",
                screens,
                named(name)
            )
        case .lastUsed(let name):
            return L(
                "profiles.which_loads.last_used",
                "Right now: %1$@ → %2$@ (last used with this many "
                    + "screens, until you choose a profile for them).",
                screens,
                named(name)
            )
        case .suggested(let name):
            return L(
                "profiles.which_loads.suggested",
                "Right now: %1$@ → %2$@ (a suggested arrangement, "
                    + "until you choose one).",
                screens,
                named(name)
            )
        case .builtInStandard(let name, let title):
            // While the Starter runs it is named so (#3644 ▸
            // Profiles page split ruling 3).
            if name == StarterSetup.name {
                return L(
                    "profiles.which_loads.starter",
                    "Right now: %1$@ → the Starter (no profile of "
                        + "yours holds these screens).",
                    screens
                )
            }
            // Named, not "a built-in layout": the name is what
            // the Presets card offers, so the two surfaces say
            // the same word. Core carries the stable English
            // name; the GUI localizes it (#96).
            return L(
                "profiles.which_loads.standard",
                "Right now: %1$@ → the built-in %2$@ (no saved "
                    + "profile matches).",
                screens,
                standardDisplayName(
                    name,
                    title: title
                )
            )
        case .placementByNumber(let active):
            // A Lua-owned config keeps owning the tiling, and no
            // built-in is adopted (#3294); "by number" names the
            // rule for an unpinned Space, a Screen pin still winning.
            // Naming a built-in would claim it replaced the config
            // (#36).
            guard let active else {
                return L(
                    "profiles.which_loads.placement_by_number",
                    "Right now: %1$@ → your Lua config keeps the "
                        + "layout; KiwiDesk places Spaces on screens "
                        + "by number.",
                    screens
                )
            }
            return L(
                "profiles.which_loads.placement_by_number_profile",
                "Right now: %1$@ → %2$@ keeps the layout; KiwiDesk "
                    + "places Spaces on screens by number.",
                screens,
                named(active)
            )
        case .none:
            return L(
                "profiles.which_loads.none",
                "Right now: %1$@ → no profile and no built-in "
                    + "layout match.",
                screens
            )
        }
    }
}

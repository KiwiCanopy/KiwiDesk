import KiwiDeskCore
import SwiftUI

/// Profiles section: lists saved profiles and loading defaults
/// (#36, #68; rebuilt in #678 Phase 3 turn 13a). Presets live in
/// the welcome tour (#3294).
struct ProfilesSection: View {
    @ObservedObject var model: SettingsModel
    /// Profile whose rename popover is presented (#843).
    @State var renameRequest: NameEditRequest?
    /// Profile whose full screen-setup list is open (#1530).
    @State var setupListRequest: ScreenSetupListRequest?
    /// Keyboard focus return anchor after row deletion (#816).
    @FocusState var returningRow: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(areaCaption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                // What loads right now leads: the page's live answer,
                // above the cards that decide it (owner, #1609).
                whichProfileLoads
                profileSection
                builtInSection
                DesktopsGroup(model: model)
                KnownSetupsGroup(model: model)
            }
            .padding(.horizontal, SettingsMetrics.paneInset)
            .settingsPageBottom()
        }
    }

    private var areaCaption: String {
        L(
            "profiles.area.caption",
            "A profile is a set of Spaces with their layouts and shortcuts, "
                + "remembered per screen setup."
        )
    }

    private var profileSection: some View {
        SettingsSection(
            SettingsCatalog.profiles.savedProfiles,
            caption: L(
                "profiles.saved.caption",
                "A profile loads on the screen setups it holds, "
                    + "unless a Desktop is bound to another."
            )
        ) {
            if orderedSummaries.isEmpty && model.brokenProfiles.isEmpty {
                Text(noProfilesCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(orderedSummaries) { summary in
                profileRow(summary)
            }
            if let note = oneOwnerNote {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            if !model.brokenProfiles.isEmpty {
                brokenGroup
            }
        }
    }

    /// Read while the user owns no profile, the Starter running
    /// (#3644 ▸ Profiles page split ruling 1).
    private var noProfilesCaption: String {
        L(
            "profiles.saved.empty_own",
            "You haven\u{2019}t saved a profile of your own yet, so the "
                + "Starter runs and adapts when your screens change. "
                + "%1$@ makes it a profile of your own.",
            L("footer.save_as_new_profile", "Save as New Profile…")
        )
    }

    /// The one rule the badge lines cannot show: moving a screen
    /// setup takes it from its holder (#1530, owner 2026-09-23).
    private var oneOwnerNote: String? {
        guard !orderedSummaries.isEmpty else { return nil }
        return L(
            "profiles.sets.one_owner_note",
            "Each screen setup belongs to one profile at a time. Moving "
                + "it to another profile removes it from the current one."
        )
    }

    /// The user's own profiles in display order; the Starter has
    /// its own card (#3644 ▸ Profiles page split ruling 1).
    var orderedSummaries: [ProfileSummary] {
        ProfilesFamilyRows.ownProfiles(model.profileSummaries)
    }

    /// Next focus target when deleting `name` (`DeletionFocus`).
    func neighbourAfterDeleting(_ name: String) -> String? {
        DeletionFocus.neighbour(
            after: name,
            in: orderedSummaries.map(\.name)
        )
    }

    private func profileRow(
        _ summary: ProfileSummary
    ) -> some View {
        // Centred: the counters belong to the whole text block
        // (owner eye-confirm, 2026-08-16; #1624).
        HStack(alignment: .center) {
            counters(summary)
            VStack(alignment: .leading, spacing: 3) {
                rowTitle(summary)
                screenSetupsLine(summary)
            }
            Spacer()
            if !summary.isDefault {
                makeDefaultLink(summary)
            }
            loadButton(summary)
            deleteButton(summary.name)
        }
    }

    /// The one count a row's caption names (#3644).
    func shownCount(_ summary: ProfileSummary) -> Int {
        summary.shownCount(connected: model.connectedScreenCount)
    }

    private func counters(_ summary: ProfileSummary) -> ProfileCounters {
        ProfileCounters(
            screens: summary.counts,
            spaces: summary.spaceCount,
            overrides: summary.shortcutOverrideCount
        )
    }

    private func rowTitle(
        _ summary: ProfileSummary
    ) -> some View {
        HStack(spacing: 6) {
            // One line, never wrapping under its badges; in a narrow
            // window the name shortens rather than the row overflowing.
            Text(summary.name)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
                // The counters' tooltip, read after the name (#1624).
                .accessibilityValue(counters(summary).sentence)
                .onTapGesture(count: 2) {
                    beginRename(summary.name)
                }
            renameButton(summary.name)
            if summary.name == model.activeProfile {
                BadgeChip(
                    label: L("profiles.badge.loaded", "loaded")
                )
            }
            if summary.isDefault {
                BadgeChip(label: defaultBadge(shownCount(summary)))
            }
            // Only the exception is marked: sharing is the default
            // (#1752), and a Lua-owned config has no shared look.
            if model.guiManaged,
                model.lookReachStored[summary.name] == false
            {
                BadgeChip(label: L("looks.reach.own", "Own look"))
            }
        }
    }

    /// A default is per screen count, so the badge says which
    /// (#1530) — the count last, behind a label (localization.md).
    private func defaultBadge(_ count: Int) -> String {
        L("profiles.badge.default_for", "default · screens: %1$d", count)
    }
}

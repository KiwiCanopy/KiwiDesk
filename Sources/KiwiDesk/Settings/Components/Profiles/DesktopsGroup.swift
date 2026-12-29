import KiwiDeskCore
import SwiftUI

/// Settings group for binding profiles to macOS Desktops (#7,
/// #678, #768, #888). The rows are live under every edit target
/// — bindings are a global table, filed by a stored-profile Save
/// too — and inert only where that Save has no sidecar to file
/// one, the one gate the resolver answers (#1392). Its cause is
/// off this surface, so the reason draws INLINE, outside the
/// dim (#815).
struct DesktopsGroup: View {
    @ObservedObject var model: SettingsModel
    @State private var expanded: Bool
    /// The Screen count menu's pick; nil shows the connected
    /// count (#3644).
    @State var pickedCount: Int?

    init(model: SettingsModel) {
        self.model = model
        _expanded = State(
            initialValue: Self.startsExpanded(
                bindings: model.config.profileBindings
            )
        )
    }

    /// The card opens on what the user has set: collapsed while no
    /// Desktop holds a binding — every Desktop still draws a row —
    /// open once one does (owner, 2026-09-24).
    static func startsExpanded(
        bindings: [DesktopKey: DesktopBinding]
    ) -> Bool {
        !bindings.isEmpty
    }
    /// The picker a screen-setup row's add or removal hands
    /// focus to (#1609).
    @FocusState var focusedSlot: BindingFocus?

    var gates: ProfilesGates {
        ProfilesGates(
            editingStoredProfile: model.editingStoredProfile,
            connectedScreens: model.displays.count,
            guiManaged: model.guiManaged,
            sidecarExists: model.sidecarExists
        )
    }

    var body: some View {
        let reason = gates.inertReason(
            for: .profiles(.profileBindings)
        )
        SettingsDisclosure(
            SettingsCatalog.profiles.desktops,
            chrome: .card,
            isExpanded: $expanded
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text(intro)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                countMenu
                rows.modifier(GreyOut(active: reason != nil))
                if let reason {
                    Text(ProfilesGateHelp.sentence(for: reason))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(
                            horizontal: false,
                            vertical: true
                        )
                }
            }
            .padding(.top, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        } accessory: {
            HelpButton(
                explanation: helpText,
                subject: L(
                    "desktops.title",
                    "Profiles per macOS Desktop"
                )
            )
        }
    }

    /// Help explanation for the main-screen authority (#888,
    /// ui-designer 2026-08-18). Descriptive, never prescriptive —
    /// the retired shape was ambient advice with a one-click
    /// flip; the checkbox is quoted verbatim so System Settings'
    /// own search finds it (config-vocabulary.md's ask).
    private var helpText: String {
        L(
            "desktops.help",
            "Only a Desktop on your main screen selects a "
                + "profile, because macOS's \"Displays have "
                + "separate Spaces\" gives every screen its own "
                + "Desktops by default. Turn it off, in System "
                + "Settings ▸ Desktop & Dock, and every Desktop "
                + "is shared across your screens instead — all "
                + "of them able to select one, at the cost of "
                + "each screen's own menu bar, its own Dock, and "
                + "fullscreen windows that no longer blank the "
                + "others. For each screen count, a Desktop can "
                + "load a profile on each screen setup you add, and "
                + "one on all other screen setups. A screen setup "
                + "you added comes first; otherwise the profile for "
                + "all other screen setups loads, even over the "
                + "profile that holds those screens."
        )
    }

    private var intro: String {
        L(
            "desktops.intro",
            "These are your Mac's own Desktops, from Mission "
                + "Control — not KiwiDesk's Spaces; under each "
                + "is the screen it is on, or was last seen on "
                + "while it isn't present. Pick a profile to "
                + "load automatically when a Desktop activates "
                + "on your main screen (the one with the menu "
                + "bar)."
        )
    }

    /// The shown count's group, then the orphans (#1436, #3644).
    /// A count with no saved profile has no group — a None-only
    /// picker is a dead control — so the connected count with
    /// none takes the caption in its place while it is shown; with
    /// no display reading there is no connected count to speak of.
    @ViewBuilder private var rows: some View {
        if desktopRows.isEmpty {
            emptyHint
        } else {
            if counts.leading == nil, let connected = counts.connected,
                shownCount == connected
            {
                caption(noProfileForCount)
            }
            ForEach(shownGroups, id: \.self) { group in
                groupView(group)
            }
        }
    }

    @ViewBuilder private func groupView(
        _ group: BindingGroup
    ) -> some View {
        switch group {
        case .count(let count, let leads, let rows):
            if drawsHeader(leads: leads) {
                SettingsGroupHeader(countTitle(count)).padding(.top, 4)
            }
            ForEach(rows, id: \.key) { row in
                desktopBlock(row, count: count, leads: leads)
            }
        case .orphans(let orphans):
            // Core's verdict (#2324 ruling 10): a profile that is
            // gone reads as missing, a file that exists and will
            // not decode as "Couldn't load".
            // A saved profile pinned to a count no profile knows is
            // listed under that count, never as missing (#3644).
            let unreadable = orphans.filter(\.unreadable)
            let missing = orphans.filter {
                !$0.unreadable && $0.strayCount == nil
            }
            let stray = orphans.filter {
                !$0.unreadable && $0.strayCount != nil
            }
            if !missing.isEmpty {
                SettingsGroupHeader(
                    L("desktops.missing.title", "Missing profiles")
                )
                ForEach(missing, id: \.self) { orphan in
                    orphanRow(orphan.row, profile: orphan.profile)
                }
            }
            ForEach(
                Array(Set(stray.compactMap(\.strayCount))).sorted(),
                id: \.self
            ) { count in
                SettingsGroupHeader(countTitle(count))
                ForEach(
                    stray.filter { $0.strayCount == count },
                    id: \.self
                ) { orphan in
                    orphanRow(orphan.row, profile: orphan.profile)
                }
            }
            if !unreadable.isEmpty {
                SettingsGroupHeader(
                    L("profiles.broken.title", "Couldn't load")
                )
                ForEach(unreadable, id: \.self) { orphan in
                    orphanRow(orphan.row, profile: orphan.profile)
                }
            }
        }
    }

    /// A header only where no menu names the count and the one
    /// group drawn is not the connected count's — a single-count
    /// user sees the card unchanged.
    private func drawsHeader(leads: Bool) -> Bool {
        countChoices.count < 2 && !leads
    }

    private var emptyHint: some View {
        caption(
            L(
                "desktops.empty",
                "No native macOS Desktops detected. Add "
                    + "Desktops in Mission Control to bind "
                    + "profiles."
            )
        )
    }

    private var noProfileForCount: String {
        let connected = model.displays.count
        return connected == 1
            ? L(
                "desktops.no_profile_for_count.one",
                "No profile is saved for 1 screen yet, so no "
                    + "Desktop binding applies right now."
            )
            : L(
                "desktops.no_profile_for_count.many",
                "No profile is saved for %1$d screens yet, so no "
                    + "Desktop binding applies right now.",
                connected
            )
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .dimsWhenDisabled()
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Rows from the one derivation the census shares
    /// (`ProfilesFamilyRows.desktops`), which gives a dormant
    /// record a row of its OWN even where a live Desktop holds
    /// the number it was last seen at.
    var desktopRows: [DesktopRow] {
        ProfilesFamilyRows.desktops(
            onMain: model.desktops.main,
            keys: model.desktops.keys,
            present: model.desktops.presentKeys,
            screens: model.desktops.screens,
            bindings: model.config.profileBindings
        )
    }

    /// The groups from the same derivation the census expands
    /// (`ProfilesFamilyRows.bindingGroups`), narrowed to the
    /// shown count.
    private var shownGroups: [BindingGroup] {
        ProfilesFamilyRows.groups(
            ProfilesFamilyRows.bindingGroups(
                rows: desktopRows,
                counts: counts,
                resolver: bindingResolver
            ),
            showing: shownCount
        )
    }

    var counts: BindingCounts {
        ProfilesFamilyRows.bindingCounts(
            profiles: model.profiles.summaries,
            connected: model.displays.count
        )
    }

    var bindingResolver: BindingResolver {
        BindingResolver(
            model.profiles.summaries,
            resolutions: model.bindingResolutions,
            liveID: model.activeProfileID
        )
    }

    /// A live Desktop's record may still sit under the number it
    /// was filed at before Core re-keyed it, so a row looks under
    /// both of its keys — otherwise the picker reads empty for a
    /// binding the user can see on the row above.
    ///
    /// A DORMANT identity row has no twin: its number is where
    /// it was last seen, which a live Desktop may hold now, and
    /// that Desktop's own record is not this row's to drop.
    func twin(_ key: DesktopKey) -> DesktopKey? {
        guard case .identity = key,
            let row = desktopRows.first(where: { $0.key == key }),
            !row.isDormant
        else { return nil }
        return .number(row.number)
    }
}

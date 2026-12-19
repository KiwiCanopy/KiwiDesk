import KiwiDeskCore
import SwiftUI

/// The profile row's Make Default control and its badge (#4088).
extension ProfilesSection {
    /// A plain link for one known count, a menu of them for more;
    /// gone once the profile is the default for every one.
    @ViewBuilder
    func makeDefaultControl(_ summary: ProfileSummary) -> some View {
        let choices = DefaultCountChoice.all(
            for: summary,
            among: model.profileSummaries,
            connected: model.connectedScreenCount
        )
        if choices.contains(where: { !$0.isDefault }) {
            if choices.count == 1 {
                makeDefaultLink(summary, count: choices[0].count)
            } else {
                makeDefaultMenu(summary, choices: choices)
            }
        }
    }

    /// Inline text link to make the profile this Mac's default for
    /// `count`; a dormant one may be (#3648).
    private func makeDefaultLink(
        _ summary: ProfileSummary,
        count: Int
    ) -> some View {
        Button {
            model.setDefaultProfile(summary.name, count: count)
        } label: {
            Text(makeDefaultTitle(count))
                .underline()
        }
        .buttonStyle(.plain)
        .font(.caption)
        .linkHover()
    }

    /// The link's face over a menu; a checked entry clears.
    private func makeDefaultMenu(
        _ summary: ProfileSummary,
        choices: [DefaultCountChoice]
    ) -> some View {
        Menu {
            ForEach(choices) { choice in
                Toggle(
                    Self.choiceTitle(choice),
                    isOn: Binding(
                        get: { choice.isDefault },
                        set: { on in
                            model.setDefaultProfile(
                                on ? summary.name : nil,
                                count: choice.count
                            )
                        }
                    )
                )
            }
        } label: {
            HStack(spacing: 3) {
                Text(L("profiles.make_default.menu", "make default for"))
                    .underline()
                Image(systemName: "chevron.down")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
        }
        // The button style draws the face whole; a borderless menu
        // drops its font and underline.
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .font(.caption)
        .fixedSize()
        // Inside the neutral ink, whose colour it must outrank.
        .linkHover()
        .neutralMenuLabel()
        .accessibilityLabel(
            L(
                "profiles.make_default.menu.ax",
                "Make “%1$@” the default",
                summary.name
            )
        )
        .accessibilityValue(
            summary.isDefault ? defaultBadge(summary.defaultCounts) : ""
        )
    }

    /// A default is per screen count, so the link names its count
    /// — the number last, as the badge beside it does (owner,
    /// 2026-09-24).
    func makeDefaultTitle(_ count: Int) -> String {
        count == 1
            ? L("profiles.make_default.one", "make default for 1 screen")
            : L(
                "profiles.make_default.many",
                "make default for %1$d screens",
                count
            )
    }

    static func choiceTitle(_ choice: DefaultCountChoice) -> String {
        guard !choice.isInProfile else { return screensPhrase(choice.count) }
        return choice.count == 1
            ? L(
                "profiles.screens.not_in_profile.one",
                "1 screen (not in this profile yet)"
            )
            : L(
                "profiles.screens.not_in_profile.many",
                "%1$d screens (not in this profile yet)",
                choice.count
            )
    }

    /// A default is per screen count, so the badge says which
    /// (#1530) — the counts last, behind a label (localization.md).
    func defaultBadge(_ counts: Set<Int>) -> String {
        L(
            "profiles.badge.default_for",
            "default · screens: %1$@",
            screenCountList(counts)
        )
    }
}

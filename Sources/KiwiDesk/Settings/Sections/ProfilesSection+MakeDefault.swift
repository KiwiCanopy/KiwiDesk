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
            among: model.profiles.summaries,
            connected: model.profiles.connectedScreenCount
        )
        if DefaultCountChoice.offersOne(choices) {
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
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.plain)
        .font(.caption)
        .linkHover()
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

    /// A default is per screen count, so the badge says which
    /// (#1530) — the counts last, behind a label (localization-labels.md).
    func defaultBadge(_ counts: Set<Int>) -> String {
        L(
            "profiles.badge.default_for",
            "default · screens: %1$@",
            screenCountList(counts)
        )
    }
}

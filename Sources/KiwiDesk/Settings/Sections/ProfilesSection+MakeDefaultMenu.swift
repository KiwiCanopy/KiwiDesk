import KiwiDeskCore
import SwiftUI

/// Make Default over several screen counts (#4088).
extension ProfilesSection {
    /// The link's face over a menu; a checked entry clears.
    func makeDefaultMenu(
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
            summary.isDefaultForAnyCount
                ? defaultBadge(summary.defaultCounts) : ""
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
}

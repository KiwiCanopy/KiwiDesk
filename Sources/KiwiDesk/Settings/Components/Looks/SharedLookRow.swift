import KiwiDeskCore
import SwiftUI

/// "Shared look" (#1752): the Look card's first row (#4152 ▸ lane
/// 4), choosing whether this page's profile wears the one shared look
/// or keeps its own (#2820), and naming who else wears it. It governs
/// the looks beneath it, Colors & glass and the animation switches; the
/// speed is app-wide.
struct SharedLookRow: View {
    @ObservedObject var model: SettingsModel
    @State var shareRequest: LookShareRequest?

    /// The profile whose page this is: the stored one being edited,
    /// else the loaded one; nil while a built-in layout is live.
    var edited: String? {
        model.editingProfile ?? model.activeProfile
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Its words outgrow the label column's row in some catalogs.
            SettingsRowShape(alwaysStacks: true) {
                SettingsRowLabel(
                    label: Self.choiceTitle,
                    help: L(
                        "looks.shared.caption",
                        "A look is every color, the bars' styling, "
                            + "Liquid Glass, the focus border's shape, "
                            + "the window gaps and the animations."
                    )
                )
            } control: {
                choice
                    // The strip alone: the label's `?` and the lines
                    // under it say why.
                    .modifier(
                        GreyOut(
                            active: greyReason != nil || model.lookSwitchHeld
                        )
                    )
            }
            .searchAnchored(SettingsCatalog.colors.sharedLook)
            if let greyReason {
                Text(greyReason)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let edited {
                notes(edited)
                if model.lookSwitchHeld {
                    Text(
                        L(
                            "looks.reach.unsaved",
                            "Save or revert your changes first."
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                }
            }
        }
        .sheet(item: $shareRequest) { request in
            LookShareSheet(request: request) { choice, saveFirst in
                answer(request, choice, saveFirst: saveFirst)
            }
        }
    }

    /// Why the control greys: a Lua-owned config sets its own look,
    /// and a built-in layout has no file to own one in.
    private var greyReason: String? {
        if !model.guiManaged {
            return L(
                "looks.reach.lua_owned",
                "Your configuration is written in init.lua, which sets "
                    + "the look itself."
            )
        }
        guard edited == nil else { return nil }
        return L(
            "looks.reach.built_in",
            "Save this layout as a profile to choose whether it "
                + "shares the look."
        )
    }

    @ViewBuilder
    private func notes(_ profile: String) -> some View {
        let follows = model.lookFollows[profile] == true
        let users = model.sharedLookUsers(besides: profile)
        VStack(alignment: .leading, spacing: 2) {
            Text(
                follows
                    ? L(
                        "looks.shared.follows",
                        "Changing the look reaches every profile that "
                            + "uses it."
                    )
                    : L(
                        "looks.shared.own",
                        "This profile has its own look — changing it "
                            + "reaches no other profile."
                    )
            )
            .foregroundStyle(SettingsTheme.ink2)
            if follows, !users.isEmpty {
                Text(
                    L(
                        "looks.shared.also_used_by",
                        "Also used by %1$@.",
                        LocalizedList.join(users)
                    )
                )
                .foregroundStyle(SettingsTheme.ink3)
            }
        }
        .font(.caption)
        .fixedSize(horizontal: false, vertical: true)
    }
}

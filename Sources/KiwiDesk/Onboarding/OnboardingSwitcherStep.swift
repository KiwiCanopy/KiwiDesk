import KiwiDeskCore
import SwiftUI

/// The tour's ⌘⇥ page (#3952): what KiwiHub adds to the macOS App
/// Switcher, each claim true on macOS 27.3, then the two answers.
struct OnboardingSwitcherStep: View {
    let model: OnboardingModel

    private var switcher: OnboardingSwitcherModel { model.switcher }
    private var chord: String { Self.glyphs(.commandTab) }

    /// An answer's chord as Settings ▸ Shortcuts draws it.
    private static func glyphs(_ chord: SwitcherChord) -> String {
        OnboardingKeys.rendered(combo: chord.combo) ?? chord.combo
    }

    var body: some View {
        OnboardingPage(
            title: L(
                "onboarding.switcher.title",
                "Use KiwiHub for %1$@?",
                chord
            ),
            body1: L(
                "onboarding.switcher.body",
                "It works like the macOS App Switcher: hold %1$@, press "
                    + "%2$@, then let go to switch. %3$@ and %4$@ work "
                    + "too.",
                "⌘",
                "⇥",
                "⌘Q",
                "⌘H"
            ),
            hint: L(
                "onboarding.switcher.hint",
                "Change this later under %1$@ ▸ %2$@.",
                L("settings.title", "Settings"),
                SettingsDestination.shortcuts.title
            ),
            back: model.back
        ) {
            VStack(alignment: .leading, spacing: 24) {
                gains.padding(.top, 8)
                VStack(alignment: .leading, spacing: 12) {
                    if switcher.refused { refusal }
                    choices
                }
                .onboardingCard()
            }
        } action: {
            OnboardingContinueButton(model: model) {
                switcher.commit { model.continueAfterSwitcher() }
            }
        }
        .onChange(of: switcher.refused) { _, refused in
            if refused { _ = DelayedAnnouncement.schedule(refusedCaption) }
        }
    }

    /// Beside the greyed answer, never inside it, so it stays read.
    private var refusal: some View {
        Text(refusedCaption)
            .font(.system(size: 14))
            .foregroundStyle(SettingsTheme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var gains: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(
                L(
                    "onboarding.switcher.gains",
                    "With KiwiHub you can also:"
                )
            )
            gain(
                L(
                    "onboarding.switcher.windows",
                    "Pick a window, not just an app, with %1$@ and %2$@.",
                    "↑",
                    "↓"
                )
            )
            gain(
                L(
                    "onboarding.switcher.away",
                    "Switch to windows that are minimized, in full screen or "
                        + "on other Desktops."
                )
            )
            gain(
                L(
                    "onboarding.switcher.close",
                    "Close the selected window with %1$@.",
                    "⌘W"
                )
            )
        }
        .font(.system(size: 14))
        .foregroundStyle(SettingsTheme.ink)
    }

    private func gain(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "•").accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 4)
        .accessibilityElement(children: .combine)
    }

    private var choices: some View {
        @Bindable var switcher = switcher
        return Picker(
            L("onboarding.switcher.picker", "Switcher for %1$@", chord),
            selection: $switcher.choice
        ) {
            option(
                L(
                    "onboarding.switcher.yes",
                    "Yes, replace the macOS App Switcher"
                ),
                dimmed: switcher.refused
            )
            .padding(.bottom, 8)
            .tag(SwitcherChord.commandTab)
            .selectionDisabled(switcher.refused)
            option(
                L(
                    "onboarding.switcher.no",
                    "No, keep the macOS App Switcher"
                ),
                caption: L(
                    "onboarding.switcher.no.caption",
                    "KiwiHub opens with %1$@.",
                    Self.glyphs(.seeded)
                )
            )
            .tag(SwitcherChord.seeded)
        }
        .pickerStyle(.radioGroup)
        .labelsHidden()
    }

    private func option(
        _ name: String,
        caption: String? = nil,
        dimmed: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
                .font(.system(size: 14))
                .foregroundStyle(
                    dimmed ? SettingsTheme.ink3 : SettingsTheme.ink
                )
            if let caption {
                Text(caption)
                    .font(.system(size: 12.5))
                    .foregroundStyle(SettingsTheme.ink2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var refusedCaption: String {
        L(
            "onboarding.switcher.refused",
            "macOS did not let KiwiDesk use %1$@.",
            chord
        )
    }
}

import KiwiDeskCore
import SwiftUI

/// Tour screen for Accessibility permission setup (#678, #828).
extension OnboardingView {
    /// Initial tour screen requesting Accessibility permissions (#828).
    var grant: some View {
        OnboardingPage(
            title: grantTitle,
            body1: grantBody,
            hint: grantHintForPhase,
            hintPulses: isArranging,
            back: model.back
        ) {
            wordmark
            if model.isTrusted {
                grantedMark
            } else {
                GrantStepsCard(route: grantRoute)
            }
        } action: {
            grantActions
        }
    }

    /// One button at a time (owner, 2026-12-17): Open System
    /// Settings, Start Tiling once the grant lands, then Continue.
    /// Three buttons, never one relabelled.
    @ViewBuilder private var grantActions: some View {
        if !model.isTrusted {
            Button(
                L(
                    "common.open_system_settings",
                    "Open System Settings"
                )
            ) {
                model.onOpenSettings()
            }
            .kiwiProminentButton()
            .keyboardShortcut(.defaultAction)
        } else if !model.hasStartedTiling {
            Button(startTilingLabel) {
                model.startTiling()
            }
            .kiwiProminentButton()
            .keyboardShortcut(.defaultAction)
        } else {
            Button(L("onboarding.continue", "Continue")) {
                // It stands where Start Tiling stood, so the rest of
                // that press lands here (#3959).
                guard !continuedPress.refuses(NSApp.currentEvent)
                else { return }
                model.continueAfterAccessibility()
            }
            .kiwiProminentButton()
            .keyboardShortcut(.defaultAction)
        }
    }

    var grantRoute: GrantRoute {
        .of(model.accessibilityAccess, offersPerApp: model.offersPerApp)
    }

    private var startTilingLabel: String {
        L("common.start_tiling", "Start Tiling")
    }

    /// Title string for current grant state (OnboardingGrantPhaseTests, #801).
    var grantTitle: String {
        guard model.isTrusted else {
            return GrantText.title(grantRoute)
        }
        guard model.hasStartedTiling else {
            return L("onboarding.grant.ready.title", "KiwiDesk is ready")
        }
        return model.bootPhase == .ready
            ? L(
                "onboarding.grant.done.title",
                "Your windows are arranged"
            )
            : L(
                "onboarding.grant.arranging.title",
                "Arranging your windows"
            )
    }

    var grantBody: String {
        guard model.isTrusted else { return GrantText.lead(grantRoute) }
        guard model.hasStartedTiling else {
            return L(
                "onboarding.grant.ready.body",
                "%1$@ arranges the windows you have open now. "
                    + "Nothing moves until you press it.",
                startTilingLabel
            )
        }
        guard model.bootPhase != .ready else { return grantedBody }
        return L(
            "onboarding.grant.arranging.body",
            "On a busy Mac this takes a moment."
        )
    }

    /// Whether window arrangement scan is actively running (#801).
    var isArranging: Bool {
        model.isTrusted && model.hasStartedTiling
            && grantHintCount != nil
    }

    var grantHintForPhase: String? {
        guard model.isTrusted else { return grantHint }
        guard model.hasStartedTiling else {
            return L(
                "onboarding.grant.ready.hint",
                "Not ready yet? Start any time from the KiwiDesk "
                    + "menu in the menu bar."
            )
        }
        return BootCountText.line(for: model.bootPhase)
    }

    private var grantHintCount: (scanned: Int, total: Int)? {
        guard
            case .scanning(let scanned, let total) =
                model.bootPhase
        else { return nil }
        return (scanned, total)
    }

    private var wordmark: some View {
        Group {
            if let image = brandWordmark {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    // The four-step card needs the room (#3929).
                    .frame(
                        width: model.offersPerApp && !model.isTrusted
                            ? 72 : 180
                    )
            } else {
                Image(systemName: "rectangle.3.group")
                    .font(.system(size: 40))
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityLabel(L("brand.menu_bar_icon.a11y", "KiwiDesk"))
    }

    private var brandWordmark: NSImage? {
        colorScheme == .dark
            ? (BrandAssets.wordmarkDark ?? BrandAssets.wordmark)
            : BrandAssets.wordmark
    }

    /// Centered confirmation shown once Accessibility is granted (#828).
    private var grantedMark: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 38))
                .foregroundStyle(SettingsTheme.accent)
            Text(
                L("onboarding.grant.granted", "Permission granted")
            )
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(SettingsTheme.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 18)
        .accessibilityElement(children: .combine)
    }

    /// SIP reassurance note shown in the footer.
    private var grantHint: String {
        L(
            "onboarding.grant.trust",
            "KiwiDesk never asks you to disable System Integrity "
                + "Protection."
        )
    }

    /// Explanation of arranged windows shown once granted (#678, #818).
    private var grantedBody: String {
        L(
            "onboarding.grant.done.body",
            "Take a look behind this window — your open "
                + "windows have been arranged."
        )
    }
}

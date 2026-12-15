import KiwiDeskCore
import SwiftUI

/// Which steps the grant page teaches: macOS 27.3 moved the grant
/// to its own pane and offers a per-app one that tiling cannot
/// work with (#3929, #3930).
enum GrantRoute: Equatable {
    /// macOS before 27.3: one switch under Accessibility.
    case accessibility
    /// 27.3 and later, nothing granted.
    case override
    /// 27.3 and later, only some apps allowed.
    case someApps

    static func of(
        _ access: AccessibilityAccess,
        offersPerApp: Bool
    ) -> GrantRoute {
        guard offersPerApp else { return .accessibility }
        return access == .someApps ? .someApps : .override
    }
}

/// The grant page's words per route. The macOS names are Apple's
/// own, one key each, from System Settings' string table.
@MainActor
enum GrantText {
    static func title(_ route: GrantRoute) -> String {
        switch route {
        case .accessibility:
            L("onboarding.grant.title", "KiwiDesk needs Accessibility")
        case .override:
            L(
                "onboarding.grant.override.title",
                "KiwiDesk needs your permission"
            )
        case .someApps:
            L(
                "onboarding.grant.some_apps.title",
                "KiwiDesk can control only some apps"
            )
        }
    }

    static func lead(_ route: GrantRoute) -> String {
        switch route {
        case .accessibility:
            L(
                "onboarding.grant.lead",
                "macOS lets an app move windows only once you allow "
                    + "it."
            )
        case .override:
            L(
                "onboarding.grant.override.lead",
                "To move your windows, KiwiDesk needs access to your "
                    + "whole Mac. It uses this access to arrange your "
                    + "windows and answer your shortcuts."
            )
        case .someApps:
            L(
                "onboarding.grant.some_apps.lead",
                "Arranging your windows takes access to every app, "
                    + "including ones you install later."
            )
        }
    }

    static func steps(_ route: GrantRoute) -> [String] {
        switch route {
        case .accessibility:
            [
                L(
                    "onboarding.grant.step.open",
                    "Open Privacy & Security ▸ Accessibility"
                ),
                L("onboarding.grant.step.enable", "Switch KiwiDesk on"),
            ]
        case .override:
            [
                openPane,
                L(
                    "onboarding.grant.override.step.add",
                    "Click + and choose KiwiDesk"
                ),
                L(
                    "onboarding.grant.override.step.choose",
                    "Choose **%1$@**. Not “%2$@”, even though macOS "
                        + "highlights it.",
                    overrideButton,
                    chooseAppsButton
                ),
                L(
                    "onboarding.grant.override.step.confirm",
                    "Confirm the five warnings, then continue"
                ),
            ]
        case .someApps:
            [
                openPane,
                L(
                    "onboarding.grant.some_apps.step.remove",
                    "Select KiwiDesk and click −"
                ),
                L(
                    "onboarding.grant.some_apps.step.add",
                    "Click + and choose KiwiDesk again"
                ),
                L(
                    "onboarding.grant.some_apps.step.choose",
                    "Choose **%1$@**, not “%2$@”",
                    overrideButton,
                    chooseAppsButton
                ),
            ]
        }
    }

    private static var openPane: String {
        L(
            "onboarding.grant.override.step.open",
            "Open Privacy & Security ▸ %1$@",
            L(
                "macos.protection_override.pane",
                "System & App Protection Override"
            )
        )
    }

    private static var overrideButton: String {
        L(
            "macos.protection_override.button",
            "Override System Protections"
        )
    }

    private static var chooseAppsButton: String {
        L("macos.protection_override.choose_apps", "Choose Apps")
    }
}

/// The numbered card telling the user how to grant the access.
struct GrantStepsCard: View {
    let route: GrantRoute

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(
                Array(GrantText.steps(route).enumerated()),
                id: \.offset
            ) { index, text in
                step(index + 1, text)
            }
            waitingLine
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
        }
        .onboardingCard()
        // The page swaps its steps in place, under a VoiceOver
        // cursor that would otherwise hear nothing.
        .onChange(of: route) { _, new in
            AccessibilityNotification.Announcement(GrantText.title(new))
                .post()
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 12))
                .foregroundStyle(SettingsTheme.groupHeading)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(SettingsTheme.sunken)
                )
            Text(onboardingEmphasis(text))
                .font(.system(size: 13.5))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Status line while waiting for the grant (#828).
    private var waitingLine: some View {
        HStack(spacing: 9) {
            WaitingDot()
            Text(
                L(
                    "onboarding.grant.waiting",
                    "Waiting — this page continues by itself"
                )
            )
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12.5))
        .foregroundStyle(SettingsTheme.ink3)
        .accessibilityElement(children: .combine)
    }
}

import KiwiDeskCore
import SwiftUI

/// Settings window shell chrome: header, banners, content, and save surface
/// (#678, #4152).
extension SettingsView {

    /// The shell's fixed parts round what a root draws: the header
    /// over `blocks`, the page zone over `content`, the save pill.
    /// `inset` is the shown root's own leading inset, which centres
    /// the pill on its page.
    func chrome(
        inset: CGFloat = 0,
        @ViewBuilder _ blocks: () -> some View,
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(spacing: 0) {
            SettingsShellHeader(model: model, blocks: blocks)
                // The arriving block's height applies at once. The
                // switch's own press animates what it changes, so
                // both zones refuse it: only a root's transition and
                // its steps move (#4152 ▸ Ruling 7).
                .animation(nil, value: shellBranch)
                // A page that leaves or arrives passes under it.
                .zIndex(1)
            // `ClickAwayResignsFocus` installs a window-scoped
            // mouse-down monitor (#93) committing an edited field
            // when a click lands outside it — a zero-size,
            // hit-test-transparent probe.
            ZStack {
                ClickAwayResignsFocus()
                content()
            }
            // The save pill floats over the page at every width
            // (#678, owner ruling 2026-08-09; #4152).
            .overlay(alignment: .bottom) {
                SettingsFooter(model: model)
                    .padding(.bottom, SettingsMetrics.savePillLift)
                    .padding(.leading, inset)
                    // With the sidebar, to its page's centre.
                    .animation(
                        reduceMotion ? nil : pillShift,
                        value: shellBranch
                    )
            }
            .animation(nil, value: shellBranch)
        }
        .background(SettingsTheme.page)
        .ignoresSafeArea(.container, edges: .top)
    }

    /// The save pill's shift as the sidebar comes or goes.
    private var pillShift: Animation? {
        guard model.nav.rootArrival != .still else { return nil }
        return model.showsSimple
            ? .easeIn(duration: ShellMotion.Branch.advanced.leave)
            : ShellMotion.spring.delay(ShellMotion.Branch.advanced.wait)
    }

    /// The banners above a page, each root's own copy, so they
    /// stand inside its inset and move with it.
    @ViewBuilder var banners: some View {
        // The hold banners outrank the per-section Lua one:
        // with the core not running the whole dashboard is
        // inert. Gated here (not self-gating) so the padding
        // never reserves empty space when trusted.
        switch model.coreHold {
        case .permissionMissing:
            PermissionPausedBanner(
                onResolve: model.onResolvePermission
            )
            .padding(.horizontal, 12)
            .padding(.top, 10)
        case .notStarted:
            TilingIdleBanner(onStart: model.onStartTiling)
                .padding(.horizontal, 12)
                .padding(.top, 10)
        case .running:
            EmptyView()
        }
        if let trail = model.whatsNewTrail {
            WhatsNewTrailBanner(
                trail: trail,
                next: model.followNext,
                back: model.returnToWhatsNew,
                dismiss: model.dismissWhatsNew
            )
            .padding(.horizontal, 12)
            .padding(.top, 10)
        }
    }
}

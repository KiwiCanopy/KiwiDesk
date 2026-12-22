import KiwiDeskCore
import SwiftUI

/// Settings window shell chrome: header, banners, content, and save surface
/// (#678, #4152).
extension SettingsView {

    /// Shared chrome wrapper for detail and raw config editor.
    @ViewBuilder func chrome(
        @ViewBuilder _ content: () -> some View
    ) -> some View {
        VStack(spacing: 0) {
            SettingsHeaderBar(model: model)
                // Lift header z-index so search dropdown paints over content.
                .zIndex(1)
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
            }
        }
        .background(SettingsTheme.page)
        .ignoresSafeArea(.container, edges: .top)
    }
}

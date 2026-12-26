import KiwiDeskCore
import SwiftUI

/// Phase 1 of settings reveal navigation pipeline (#277, #326).
extension SettingsView {
    /// Applies destination and surface from a pending reveal —
    /// the ONLY consumer of `pendingReveal`, and it clears it;
    /// phase 2 goes to `pendingScroll`, one writer one clearer
    /// (`SettingsAnchor.resolved`, #277, #678). LOAD-BEARING
    /// PLACEMENT: the `.onChange`/`.onAppear` pair calling this
    /// sits on the outer `Group`, ABOVE the `editingLua` branch —
    /// the sole reason a request arriving in Lua mode resolves
    /// later. Moving it into `structuredShell` looks like a
    /// tidy-up and silently kills the #326 bridge, every test
    /// green.
    func apply(_ request: SettingsAnchor?) {
        guard let request else { return }
        model.nav.pendingReveal = nil
        guard
            let resolved = request.resolved(
                editingStoredProfile: model.editingStoredProfile
            )
        else { return }
        model.navigate(to: resolved.destination)
        // Every KiwiVision anchor but the strip's lives on the
        // Default page, and a landing names no lens (#2103).
        if resolved.destination == .kiwiVision {
            model.nav.kiwiVisionLens = nil
        }
        // A Bars landing shows All screens, so a bar-level row a hit
        // names is drawn, and a per-area hit lands on the picker
        // (#3612).
        if resolved.destination == .bars {
            model.nav.barsScope = nil
        }
        var scroll = resolved.scroll
        switch resolved.surface {
        case .main:
            break
        case .layoutMode(let mode):
            model.nav.layoutModeTab = mode
            // A row at rest names no anchor: land on the card that
            // holds it, picked already or not (#4152 ▸ lane 7).
            scroll = scroll ?? SettingsCatalog.layoutMode(mode).id
        case .space(let space):
            model.nav.openSpace = space
            // One the profile does not list stands in a view-only row.
            model.settleOpenSpace()
            scroll =
                model.nav.openSpace == nil
                ? LiveOnlySpaceRow.anchor(space)
                : SpacesSection.anchor(space)
        case .appRule(let app):
            // Scroll and flash, as the search lands — no focus: a
            // navigation moves focus only where macOS would (#991).
            scroll = AppRulesSection.card(holding: app, in: model)?.id
        case .newLens:
            model.nav.kiwiVisionAddRequested = true
        }
        // A hit picks the Shortcuts part that holds it, over the
        // one remembered (#3184).
        if resolved.destination == .shortcuts, let scroll {
            model.showShortcutsSegment(holding: scroll)
        }
        // Unconditional, nil included: guarding a nil→nil publish
        // would stop a destination-only request from CLEARING an
        // unconsumed `pendingScroll`, and the driver would wash
        // the old anchor inside the new destination.
        model.nav.pendingScroll = scroll
        model.nav.setRevealTarget(scroll)
    }
}

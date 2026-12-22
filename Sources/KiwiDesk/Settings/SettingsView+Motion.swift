import SwiftUI

/// The shell's transitions (#2737 ruling 13). They play only under
/// the root switch's spring; a sidebar row swaps pages at once.
/// A transition's own timing names the Reduce Motion gate in its
/// argument.
extension SettingsView {
    /// Simple's sections arrive card by card under a switch
    /// (`SimpleConverge`, #2777), and otherwise fade in; it always
    /// leaves fading, ahead of Advanced's page.
    var simpleTransition: AnyTransition {
        let fade = AnyTransition.opacity.animation(
            reduceMotion ? nil : .easeOut(duration: ShellMotion.simpleFade)
        )
        return .asymmetric(
            insertion: model.nav.convergePending ? .identity : fade,
            removal: fade
        )
    }

    /// Advanced's page fades in — under the switch and when a link
    /// from Simple lands on it — and recedes as Simple's sections
    /// gather; a sidebar row swaps pages at once (#4152 ▸ Ruling 7
    /// is lane 3's).
    var pageTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity,
            removal: .modifier(
                active: ShellRecede(active: true),
                identity: ShellRecede(active: false)
            )
        )
    }

    /// The sidebar slides in from the leading edge with the page.
    var sidebarTransition: AnyTransition { .move(edge: .leading) }
}

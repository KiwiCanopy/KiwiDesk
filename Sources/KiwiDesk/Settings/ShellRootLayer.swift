import SwiftUI

/// One root's title block or page as the shell swaps it (#4152 ▸
/// Ruling 7). It leaves as one block; it arrives through its
/// `arrivalStep`s. A switch back mid-way turns the block round from
/// where it is, with no wait.
struct ShellRootTransition: Transition {
    let root: ShellMotion.Branch

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(ShellRootLayer(root: root, phase: phase))
    }
}

private struct ShellRootLayer: ViewModifier {
    let root: ShellMotion.Branch
    let phase: TransitionPhase
    @Environment(\.rootArrival) private var arrival
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let gone = phase == .didDisappear
        let arriving = phase == .willAppear
        content
            .environment(\.rootDropping, arriving && arrival == .drops)
            .environment(\.rootWait, root.wait)
            .opacity(arriving && arrival == .fades ? 0 : 1)
            .animation(
                reduceMotion ? nil : ShellMotion.fade.delay(root.wait),
                value: arriving
            )
            .offset(y: gone ? -ShellMotion.lift : 0)
            .opacity(gone ? 0 : 1)
            .animation(
                reduceMotion ? nil : blockMotion(gone: gone),
                value: gone
            )
            .allowsHitTesting(!gone)
            .accessibilityHidden(gone)
    }

    private func blockMotion(gone: Bool) -> Animation? {
        guard arrival != .still else { return nil }
        return gone
            ? .easeIn(duration: root.leave) : .easeOut(duration: root.leave)
    }
}

/// The sidebar sliding in and out past the window's leading edge.
/// It takes no fade: glass faded reads as a second material.
struct ShellSidebarTransition: Transition {
    let span: CGFloat

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(ShellSidebarLayer(span: span, phase: phase))
    }
}

private struct ShellSidebarLayer: ViewModifier {
    let span: CGFloat
    let phase: TransitionPhase
    @Environment(\.rootArrival) private var arrival
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let gone = phase == .didDisappear
        content
            .offset(x: phase.isIdentity ? 0 : -span)
            .animation(
                reduceMotion
                    ? nil
                    : slide(
                        ShellMotion.spring.delay(
                            ShellMotion.Branch.advanced.wait
                        )
                    ),
                value: phase == .willAppear
            )
            .animation(
                reduceMotion
                    ? nil
                    : slide(
                        gone
                            ? .easeIn(
                                duration: ShellMotion.Branch.advanced.leave
                            ) : ShellMotion.spring
                    ),
                value: gone
            )
            .allowsHitTesting(!gone)
            .accessibilityHidden(gone)
    }

    private func slide(_ animation: Animation) -> Animation? {
        arrival == .still ? nil : animation
    }
}

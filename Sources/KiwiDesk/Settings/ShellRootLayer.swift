import SwiftUI

/// One root's title block or page as the shell swaps it (#4152 ▸
/// Ruling 7). It leaves as one block; it arrives through its
/// `arrivalStep`s. A switch back mid-way turns the block round from
/// where it is, with no wait.
private struct ShellRootTransition: Transition {
    let root: ShellMotion.Branch

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(ShellRootLayer(root: root, phase: phase))
    }
}

extension View {
    /// Mounts a title block or a page as `root`'s. The stack is the
    /// point: a step sitting directly on the view a transition is
    /// put on resolves outside it and never sees its values.
    func shellRoot(_ root: ShellMotion.Branch) -> some View {
        VStack(spacing: 0) { self }
            .transition(ShellRootTransition(root: root))
    }
}

/// Its animations are scoped to what they move: one put over the
/// whole block reaches a picker laying out for the first time, whose
/// highlight then slides into place.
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
            .animation(
                reduceMotion ? nil : ShellMotion.fade.delay(root.wait)
            ) { $0.opacity(arriving && arrival == .fades ? 0 : 1) }
            .animation(reduceMotion ? nil : blockMotion(gone: gone)) {
                $0.offset(y: gone ? -ShellMotion.lift : 0)
                    .opacity(gone ? 0 : 1)
            }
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
                    : slide(ShellMotion.sidebar(leaves: false)),
                value: phase == .willAppear
            )
            .animation(
                reduceMotion
                    ? nil
                    : slide(ShellMotion.sidebar(leaves: gone, waits: false)),
                value: gone
            )
            .allowsHitTesting(!gone)
            .accessibilityHidden(gone)
    }

    private func slide(_ animation: Animation) -> Animation? {
        arrival == .still ? nil : animation
    }
}

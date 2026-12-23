import SwiftUI

/// A page's one column (#4152 ▸ Rulings 5 and 7): its items stacked,
/// the page's side room, and the save pill's room at the end. Every
/// section's scroll view holds one; the items number themselves for
/// the root's arrival.
struct SettingsPageColumn<Content: View>: View {
    var spacing: CGFloat = 20
    @ViewBuilder let content: Content

    var body: some View {
        ArrivalColumn(spacing: spacing) { content }
            .padding(.horizontal, SettingsMetrics.paneInset)
            .settingsPageBottom()
    }
}

/// A leading stack whose every drawn item is one arrival step, in
/// order. An item is a direct child: what a card builds later, or
/// draws inside itself, moves with it.
struct ArrivalColumn<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        _VariadicView.Tree(ArrivalColumnRoot(spacing: spacing)) {
            content
        }
    }
}

/// `Group(subviews:)` needs macOS 15; until the deployment target
/// reaches it, this is the one place that names the underscored type.
private struct ArrivalColumnRoot: _VariadicView.UnaryViewRoot {
    let spacing: CGFloat

    func body(children: _VariadicView.Children) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(children.enumerated()), id: \.element.id) {
                index,
                child in
                child.arrivalStep(index)
            }
        }
    }
}

/// One item of an arriving root: it fades in and drops into its
/// place, `index` steps after the first.
private struct ArrivalStep: ViewModifier {
    let index: Int
    @Environment(\.rootDropping) private var dropping
    @Environment(\.rootWait) private var wait
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let delay = wait + ShellMotion.stepDelay(index)
        content
            .opacity(dropping ? 0 : 1)
            .animation(
                reduceMotion ? nil : ShellMotion.fade.delay(delay),
                value: dropping
            )
            .offset(y: dropping ? -ShellMotion.lift : 0)
            .animation(
                reduceMotion ? nil : ShellMotion.drop.delay(delay),
                value: dropping
            )
    }
}

extension View {
    /// Takes step `index` of the root's arrival. The title block and
    /// whatever is fixed above a page's scroll view take step 0.
    func arrivalStep(_ index: Int) -> some View {
        modifier(ArrivalStep(index: index))
    }
}

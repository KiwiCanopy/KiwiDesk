import AppKit
import SwiftUI

/// A view in an off-screen window, for a suite that asks whether it
/// fits (#4478, `FitHostRoutingTests`). It never becomes key, so a test
/// of focus or clicks makes its own. Three things keep a sweep over
/// every language short, each measured alone: the window is made
/// before it gets the view, a turn waits for nothing, and `close`
/// empties the view.
@MainActor
final class FitHost {
    private let controller: NSHostingController<AnyView>
    private let window: NSWindow

    init(_ content: some View, width: CGFloat, height: CGFloat = 2000) {
        controller = NSHostingController(rootView: AnyView(content))
        // A view wider than the window stays in it, as on a page.
        controller.sizingOptions = []
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentViewController = controller
        resize(width: width, height: height)
    }

    var view: NSView { controller.view }

    /// Draws `content` in the same window; a view of the same type
    /// keeps its state.
    func show(_ content: some View) {
        controller.rootView = AnyView(content)
    }

    func resize(width: CGFloat, height: CGFloat) {
        window.setContentSize(NSSize(width: width, height: height))
    }

    /// Lays out and lets the view answer, at most `turns` times; stops
    /// at `done`, and answers whether it held. A turn handles what is
    /// due and waits for nothing: a sweep spends it once per page and
    /// language.
    @discardableResult
    func settle(
        turns: Int = 5,
        until done: () -> Bool = { false }
    ) -> Bool {
        for _ in 0..<turns {
            view.layoutSubtreeIfNeeded()
            if done() { return true }
            RunLoop.main.run(until: Date())
        }
        return done()
    }

    /// What the view takes of `width` by `height`.
    func size(
        in width: CGFloat,
        height: CGFloat = 8000
    ) -> CGSize {
        controller.sizeThatFits(in: CGSize(width: width, height: height))
    }

    /// The content goes too: a closed window's view still answers its
    /// model, and draws again at every change the next one makes.
    func close() {
        controller.rootView = AnyView(EmptyView())
        view.layoutSubtreeIfNeeded()
        window.contentViewController = nil
        window.close()
    }
}

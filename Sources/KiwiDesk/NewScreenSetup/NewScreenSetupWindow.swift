import AppKit
import KiwiDeskCore
import SwiftUI

/// The New Screen Setup window (#3648). It comes forward with focus,
/// a ruled exception to the unsolicited-offer rule
/// (`docs/design-decisions.md` ▸ Permanent accessory mode), since it
/// asks for a decision. One at a time: a newer ask replaces it.
@MainActor
final class NewScreenSetupWindow: NSObject, NSWindowDelegate {
    /// #3646's once-per-count record, deleted at launch.
    static let retiredKey = "standard_fallback.shown_counts"

    private(set) static var open: NewScreenSetupWindow?

    let ask: NewScreenSetup
    private var window: NSWindow?

    /// `show` is the seam a test reads; the app shows the window.
    /// Nothing shows while the tour owns the screen: the next
    /// connection asks again.
    static func present(
        _ ask: NewScreenSetup,
        core: KiwiCore,
        tourShowing: Bool,
        show: (NewScreenSetupWindow, KiwiCore) -> Void = { $0.show(core: $1) }
    ) {
        guard !tourShowing else { return }
        open?.window?.close()
        show(NewScreenSetupWindow(ask), core)
    }

    /// The window, built but not shown: the update window's chrome,
    /// titled for VoiceOver and the Window menu, above the bars.
    static func makeWindow(model: NewScreenSetupModel) -> NSWindow {
        let view = NewScreenSetupView(model: model)
        let probe = NSHostingView(
            rootView: LocaleScopedRoot { view }
                .environmentObject(LocalizationManager.shared)
        )
        let window = UpdateWindowChrome.window(
            root: view,
            height: probe.fittingSize.height + UpdateWindowMetrics.titleBar,
            width: NewScreenSetupView.width
        )
        window.title = NewScreenSetupWords.title
        window.level = BarPanel.aboveLevel
        return window
    }

    private init(_ ask: NewScreenSetup) {
        self.ask = ask
    }

    private func show(core: KiwiCore) {
        Self.open = self
        let model = NewScreenSetupModel(ask: ask, core: core) {
            [weak self] in self?.window?.close()
        }
        let window = Self.makeWindow(model: model)
        window.delegate = self
        window.center()
        self.window = window
        NSApp.forceFront(window)
    }

    func windowWillClose(_ notification: Notification) {
        if Self.open === self { Self.open = nil }
    }
}

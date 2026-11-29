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

    /// What a screen report does to the window: show a newer ask,
    /// close one for screens no longer connected, or keep it. An
    /// unannounced ask for other screens — a same-count swap —
    /// replaces an open window, never opens one.
    enum Verdict: Equatable {
        case show, close, keep
    }

    /// Nothing shows while the tour owns the screen — the next
    /// connection asks again — and an ask for other screens closes
    /// first.
    static func verdict(
        open: NewScreenSetup?,
        ask: NewScreenSetup?,
        announcing: Bool,
        tourShowing: Bool
    ) -> Verdict {
        guard let ask else { return open == nil ? .keep : .close }
        if announcing { return tourShowing ? .close : .show }
        guard let open,
            !MonitorSet(monitors: open.fingerprints).matches(ask.fingerprints)
        else { return .keep }
        return .show
    }

    /// `show` is the seam a test reads; the app shows the window.
    static func present(
        _ ask: NewScreenSetup?,
        announcing: Bool,
        core: KiwiCore,
        tourShowing: Bool,
        show: (NewScreenSetupWindow, KiwiCore) -> Void = {
            $0.show(core: $1)
        }
    ) {
        let verdict = verdict(
            open: open?.ask,
            ask: ask,
            announcing: announcing,
            tourShowing: tourShowing
        )
        guard verdict != .keep else { return }
        open?.window?.close()
        open = nil
        guard verdict == .show, let ask else { return }
        show(NewScreenSetupWindow(ask), core)
    }

    /// The window, built but not shown: the update window's chrome,
    /// titled for VoiceOver and the Window menu, above the bars.
    static func makeWindow(model: NewScreenSetupModel) -> NSWindow {
        let view = NewScreenSetupView(model: model)
        let height = tallest(model)
        let window = UpdateWindowChrome.window(
            root: view,
            height: height + UpdateWindowMetrics.titleBar,
            width: NewScreenSetupView.width
        )
        window.title = NewScreenSetupWords.title
        window.level = BarPanel.aboveLevel
        return window
    }

    /// The content's height under its tallest choice, so a choice
    /// that adds lines never pushes the footer out of the window,
    /// whose height is fixed once built.
    static func tallest(_ model: NewScreenSetupModel) -> CGFloat {
        let original = model.choice
        defer { model.choose(original) }
        return model.choices.map { choice in
            model.choose(choice)
            return NSHostingView(
                rootView: LocaleScopedRoot {
                    NewScreenSetupView(model: model)
                }
                .environmentObject(LocalizationManager.shared)
            ).fittingSize.height
        }.max() ?? 0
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

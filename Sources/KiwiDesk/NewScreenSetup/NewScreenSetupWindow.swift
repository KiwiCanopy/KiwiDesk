import AppKit
import Combine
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
    /// Grows the window as a move adds a caption (#3644).
    private var growth: AnyCancellable?
    /// Runs as the window closes, answered or not: an answer wrote
    /// the profile, and an open Settings re-reads it.
    private var closed: () -> Void = {}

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
        },
        closed: @escaping () -> Void = {}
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
        let window = NewScreenSetupWindow(ask)
        window.closed = closed
        show(window, core)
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
    /// whose height only ever grows (`grow`).
    static func tallest(_ model: NewScreenSetupModel) -> CGFloat {
        model.measuring {
            let original = model.choice
            defer { model.choose(original) }
            return model.choices.map { choice in
                model.choose(choice)
                return fitting(model)
            }.max() ?? 0
        }
    }

    /// The content's natural height for the model as it stands.
    static func fitting(_ model: NewScreenSetupModel) -> CGFloat {
        NSHostingView(
            rootView: LocaleScopedRoot {
                NewScreenSetupView(model: model)
            }
            .environmentObject(LocalizationManager.shared)
        ).fittingSize.height
    }

    private init(_ ask: NewScreenSetup) {
        self.ask = ask
    }

    private func show(core: KiwiCore) {
        Self.open = self
        let model = NewScreenSetupModel(ask: ask, core: core) {
            [weak self] in self?.window?.close()
        }
        let (window, growth) = Self.open(model: model)
        self.growth = growth
        window.delegate = self
        window.center()
        self.window = window
        NSApp.forceFront(window)
    }

    /// The window `show` opens, with the watch that grows it: the
    /// one door, so a test reads the wiring `show` takes.
    static func open(
        model: NewScreenSetupModel
    ) -> (window: NSWindow, growth: AnyCancellable) {
        let window = makeWindow(model: model)
        return (window, watchGrowth(of: window, for: model))
    }

    /// Grows `window` after each redraw of `model`, which every
    /// pick, move and renumber ends in; a radio choice alone stays
    /// inside `tallest`'s measure. A redraw `tallest` makes itself
    /// is skipped, read as it is published.
    static func watchGrowth(
        of window: NSWindow,
        for model: NewScreenSetupModel
    ) -> AnyCancellable {
        model.$screens.dropFirst()
            .filter { [weak model] _ in model?.isMeasuring == false }
            .receive(on: RunLoop.main)
            .sink { [weak window, weak model] _ in
                if let window, let model { grow(window, to: model) }
            }
    }

    /// Grows `window` downwards to `model`'s tallest choice, as
    /// `makeWindow` measures it, never shrinking it, so a caption a
    /// move adds or a pick's choices never push the footer out and
    /// a Restore never makes it jump.
    static func grow(_ window: NSWindow, to model: NewScreenSetupModel) {
        let needed = tallest(model) + UpdateWindowMetrics.titleBar
        let current = window.contentRect(forFrameRect: window.frame)
            .height
        guard needed > current + 0.5 else { return }
        var frame = window.frame
        frame.origin.y -= needed - current
        frame.size.height += needed - current
        window.setFrame(frame, display: true)
    }

    func windowWillClose(_ notification: Notification) {
        growth = nil
        if Self.open === self { Self.open = nil }
        closed()
    }
}

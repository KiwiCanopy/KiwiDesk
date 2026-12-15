import AppKit
import KiwiDeskCore
import SwiftUI

/// The one window every update answer shares (#1542, #1849),
/// borrowed by the New Screen Setup window (#3648): titled, not tiled —
/// it carries no `OwnWindowTiling` mark — not miniaturizable,
/// closable, `UpdateWindowMetrics.width` wide and opening at its
/// content between the ruled heights.
@MainActor
enum UpdateWindowChrome {
    /// `showMe` is a spotlight row's hand-off to Settings (#2038),
    /// which only What's new offers.
    static func window(
        offer: UpdateOffer,
        mode: UpdateWindowMode,
        showMe: SpotlightShowMe? = nil
    ) -> NSWindow {
        window(
            root: UpdateWindowView(offer: offer, mode: mode)
                .environment(\.spotlightShowMe, showMe),
            // The probe has no window, so no title-bar inset.
            height: UpdateWindowMetrics.height(
                fitting: fittingHeight(
                    offer: offer,
                    mode: mode,
                    showMe: showMe
                ) + UpdateWindowMetrics.titleBar
            )
        )
    }

    /// What's new with its release menu (#2308): as tall as the
    /// tallest release's notes, so a pick never resizes it (#1666).
    static func window(
        menu: WhatsNewMenu,
        narration: BootNarration?,
        next: NextOnMyList?,
        showMe: SpotlightShowMe?,
        done: @escaping () -> Void,
        onShow: @escaping (UpdateOffer) -> Void
    ) -> NSWindow {
        let releases = menu.releases
        var tallest: CGFloat = 0
        for option in releases.options {
            guard let offer = releases.offer(for: option) else { continue }
            let mode = UpdateWindowMode.whatsNew(
                narration: narration,
                next: next,
                picking: ReleasePicking(
                    releases: releases,
                    selection: .constant(option)
                ),
                done: done
            )
            tallest = max(
                tallest,
                fittingHeight(offer: offer, mode: mode, showMe: showMe)
            )
            // Past the ruled maximum the window scrolls anyway.
            let fitted = tallest + UpdateWindowMetrics.titleBar
            if fitted >= UpdateWindowMetrics.maxHeight { break }
        }
        return window(
            root: WhatsNewBrowser(
                menu: menu,
                narration: narration,
                next: next,
                done: done,
                onShow: onShow
            )
            .environment(\.spotlightShowMe, showMe),
            height: UpdateWindowMetrics.height(
                fitting: tallest + UpdateWindowMetrics.titleBar
            )
        )
    }

    /// The window around any of its states, at `height` and, for a
    /// state narrower than the notes, `width`.
    static func window<Root: View>(
        root: Root,
        height: CGFloat,
        width: CGFloat = UpdateWindowMetrics.width
    ) -> NSWindow {
        // KiwiDesk's Reduce Motion, read at the show (#3252).
        let root = root.environment(
            \.kiwiDeskReduceMotion,
            ReduceMotion.isOn
        )
        let hosting = NSHostingController(
            rootView: LocaleScopedRoot { root }
                .environmentObject(LocalizationManager.shared)
        )
        hosting.sizingOptions = []
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        // The card ground is opaque (#3734); the window's own
        // background matches it under the content's edges.
        window.backgroundColor = NSColor(SettingsTheme.card)
        window.title = L("update.window.window_title", "KiwiDesk Update")
        window.isReleasedWhenClosed = false
        window.animationBehavior = .documentWindow
        window.setContentSize(
            NSSize(width: width, height: height)
        )
        return window
    }

    /// An alert-sized state (#1849, #3903): `root` measured once at
    /// its own fitting height, with no title-bar button drawn
    /// (#3937). Still `.closable`, so ⌘W reaches the delegate.
    static func alertWindow<Root: View>(root: Root) -> NSWindow {
        let probe = NSHostingView(
            rootView: LocaleScopedRoot { root }
                .environmentObject(LocalizationManager.shared)
        )
        // No title bar is drawn, so the content starts at the top.
        let window = window(
            root: root.ignoresSafeArea(.container, edges: .top),
            height: probe.fittingSize.height,
            width: UpdateWindowMetrics.alertWidth
        )
        for button in [
            NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton,
        ] {
            window.standardWindowButton(button)?.isHidden = true
        }
        return window
    }

    /// The notes' natural height at the window's width, measured
    /// once so the window opens at its content and scrolls beyond.
    private static func fittingHeight(
        offer: UpdateOffer,
        mode: UpdateWindowMode,
        showMe: SpotlightShowMe?
    ) -> CGFloat {
        let unscrolled = UpdateWindowView(
            offer: offer,
            mode: mode,
            measuring: true
        )
        .environment(\.spotlightShowMe, showMe)
        let probe = NSHostingView(
            rootView: LocaleScopedRoot { unscrolled }
                .environmentObject(LocalizationManager.shared)
        )
        return probe.fittingSize.height
    }
}

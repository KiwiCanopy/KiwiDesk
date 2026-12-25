import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Layout Defaults opens with the picked layout's tile in view, and a
/// pick made elsewhere brings its tile in (#4152 ▸ lane 7). Read off
/// the hosted strip's own scroll view at the narrowest page, where no
/// more than three tiles fit.
///
/// Main-actor spend: two hosted pages in an offscreen window, polled by
/// awaited 50 ms sleeps.
@Suite("The layout strip shows the pick", .serialized)
@MainActor
struct LayoutStripArrivalTests {
    private static let size = CGSize(width: 508, height: 600)

    private func host(_ model: SettingsModel) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: LayoutDefaultsSection(model: model)
                .frame(
                    width: Self.size.width,
                    height: Self.size.height,
                    alignment: .top
                )
        )
        return window
    }

    /// The page's one sideways scroll view: the strip.
    private func strip(in window: NSWindow) -> NSScrollView? {
        var found: NSScrollView?
        func walk(_ view: NSView) {
            if let scroll = view as? NSScrollView,
                !scroll.hasVerticalScroller
            {
                found = scroll
            }
            view.subviews.forEach(walk)
        }
        window.contentView.map(walk)
        return found
    }

    private func offset(in window: NSWindow) -> CGFloat? {
        strip(in: window)?.contentView.bounds.minX
    }

    @Test("the page opens on the picked tile")
    func arrival() async {
        LocalizationManager.shared.select("en")
        let model = makeTestModel()
        model.nav.layoutModeTab = .track
        let window = host(model)
        defer { window.orderOut(nil) }
        // The last tile in view is past two tiles' travel.
        let arrived = await pollUntil(every: .milliseconds(50)) {
            (offset(in: window) ?? 0) > 200
        }
        #expect(arrived, "offset \(offset(in: window) ?? -1)")
    }

    @Test("a pick made off the strip brings its tile in")
    func laterPick() async throws {
        LocalizationManager.shared.select("en")
        let model = makeTestModel()
        model.nav.layoutModeTab = .bsp
        let window = host(model)
        defer { window.orderOut(nil) }
        let drawn = await pollUntil(every: .milliseconds(50)) {
            (strip(in: window)?.documentView?.frame.width ?? 0)
                > Self.size.width
        }
        #expect(drawn)
        let start = try #require(offset(in: window))
        #expect(start < 1)
        model.nav.layoutModeTab = .track
        let followed = await pollUntil(every: .milliseconds(50)) {
            (offset(in: window) ?? 0) > 200
        }
        #expect(followed, "offset \(offset(in: window) ?? -1)")
    }
}

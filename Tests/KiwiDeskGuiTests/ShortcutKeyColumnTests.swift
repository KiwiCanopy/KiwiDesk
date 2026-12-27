import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Shortcuts ▸ Built-in and Personal draw their key wells in one
/// column (#3491): an app's row ends in a trash, so a trash-less
/// keyboard row holds the slot, and the wells end at one
/// x, under a legacy scroller too, whose gutter a page that fits
/// holds. Measured on the hosted page at `roomyColumn`,
/// each well found by its focus ring at the well's own width.
///
/// Main-actor spend: six hosted Shortcuts pages in an offscreen
/// window, each polled by awaited 50 ms sleeps until its wells have
/// settled.
@Suite("Shortcuts key column (#3491)", .serialized)
@MainActor
struct ShortcutKeyColumnTests {
    /// Polls that must read the same wells before they count as
    /// laid out: a page still building its parts or settling its
    /// layout reads a moving set.
    private static let steadyPolls = 6
    /// The app rows Personal draws, each with a trash; more than any
    /// other control the page repeats.
    private static let apps = 8
    /// A column every language's rows fit.
    private static let roomyColumn: CGFloat = 900

    /// The wells' trailing edges on `segment`, at least `least`,
    /// once they stop moving, after requiring that the page scrolls
    /// exactly when `scrolls` says: a page that outgrows the window
    /// shows the host's own scroller, whatever style is forced.
    private func wellEnds(
        _ segment: ShortcutsSegment,
        least: Int,
        scrolls: Bool,
        style: NSScroller.Style? = nil,
        width: CGFloat = Self.roomyColumn
    ) async -> [CGFloat] {
        // Short enough that every segment scrolls, or tall enough
        // that Personal fits; a well's x owes the height
        // nothing else.
        let height: CGFloat = scrolls ? 1200 : 3600
        let model = makeTestModel()
        model.nav.shortcutsSegment = segment
        model.config.layers[0].bindings += (0..<Self.apps).map {
            KeyBinding(
                combo: "",
                lua: KeybindingCatalog.appCommand("com.example.app\($0)"),
                kind: .application,
                label: "App \($0)"
            )
        }
        let window = StandardScaleWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        defer { window.orderOut(nil) }
        let host = NSHostingView(
            // A switch of language rebuilds the page: another suite's
            // German must not outlast it in a drawn row (#4334).
            rootView: LocaleScopedRoot {
                ShortcutsSection(model: model)
                    .environment(\.scrollerStyleForced, style)
                    .frame(width: width, height: height, alignment: .top)
            }
            .environmentObject(LocalizationManager.shared)
        )
        window.contentView = host
        var ends: [CGFloat] = []
        var steady = 0
        // Awaited, never a run-loop spin: the page builds its parts
        // in tasks on the main actor this test would otherwise hold.
        let settled = await pollUntil(every: .milliseconds(50)) {
            // Another suite may have left German selected, whose
            // "Restore…" button counts as a well (#4334): read
            // English polls only.
            guard LocalizationManager.shared.selection == "en" else {
                LocalizationManager.shared.select("en")
                steady = 0
                return false
            }
            let now = wells(in: host).map(\.maxX).sorted()
            steady = now == ends && now.count >= least ? steady + 1 : 0
            ends = now
            return steady >= Self.steadyPolls
        }
        #expect(settled, "the wells never settled")
        let page = pageScroll(in: host)
        let content = page?.documentView?.frame.height ?? 0
        let shown = page?.contentView.bounds.height ?? 0
        #expect(page != nil, "\(segment): no scroll view")
        #expect(
            page == nil || (content > shown) == scrolls,
            "\(segment): page \(content) pt in a \(shown) pt viewport"
        )
        return ends
    }

    /// The page's vertical scroll view: the tallest in the host, so
    /// a sideways strip the page may hold is never taken for it.
    private func pageScroll(in host: NSView) -> NSScrollView? {
        var found: [NSScrollView] = []
        func walk(_ view: NSView) {
            if let scroll = view as? NSScrollView { found.append(scroll) }
            view.subviews.forEach(walk)
        }
        walk(host)
        return found.max { $0.frame.height < $1.frame.height }
    }

    /// The record wells: the focus rings at the page's commonest
    /// width at least the well's floor, which every empty or short
    /// chord's well shares; a long chord's wider well and the
    /// pop-ups, fewer, fall outside it.
    private func wells(in host: NSView) -> [CGRect] {
        var out: [CGRect] = []
        func walk(_ view: NSView) {
            if String(describing: type(of: view)) == "_FocusRingView" {
                out.append(view.convert(view.bounds, to: host))
            }
            view.subviews.forEach(walk)
        }
        walk(host)
        let floor = KeyRecorderField.labelMinWidth
        var tally: [CGFloat: Int] = [:]
        for ring in out where ring.width >= floor {
            tally[(ring.width * 2).rounded() / 2, default: 0] += 1
        }
        guard
            let well = tally.max(by: {
                // Of two widths as common, the narrower is the well's.
                ($0.value, -$0.key) < ($1.value, -$1.key)
            })?.key
        else { return [] }
        return out.filter { abs($0.width - well) < 0.5 }
    }

    /// With Built-in scrolling and Personal fitting its
    /// window, the wells share one x under the scroller
    /// this Mac shows: CI's, with no trackpad, is legacy, and a
    /// legacy scroller's gutter is held on the page that fits.
    @Test("Built-in and Personal wells end at one x")
    func oneKeyColumn() async {
        LocalizationManager.shared.select("en")
        let keys = await wellEnds(.builtIn, least: 10, scrolls: true)
        let personal = await wellEnds(
            .personal,
            least: Self.apps,
            scrolls: false
        )
        #expect(keys.count >= 10, "Built-in drew \(keys.count) wells")
        #expect(
            personal.count >= Self.apps,
            "Personal drew \(personal.count) wells"
        )
        let all = Set((keys + personal).map { ($0 * 2).rounded() / 2 })
        #expect(
            all.count == 1,
            Comment(
                rawValue: "Built-in wells end at \(Set(keys).sorted()), "
                    + "Personal wells at \(Set(personal).sorted())"
            )
        )
    }

    /// German's "Restore…" button is as wide as a well on a 1x
    /// screen, so a page drawn in German must be measured in
    /// English (#4334). `wellEnds` selects English again before it
    /// first suspends, so no other suite sees German.
    @Test("a page first drawn in German is measured in English")
    func germanPageKeepsOneColumn() async {
        LocalizationManager.shared.select("de")
        let keys = Set(await wellEnds(.builtIn, least: 10, scrolls: true))
        #expect(keys.count == 1, "\(keys.sorted())")
    }

    /// The narrowest column, where a row that cannot hold its
    /// line pushes its well out first (#4152 ▸ 2b). Personal's app
    /// rows still pass it; lane 5c fits them.
    @Test("Built-in's wells stay inside the narrowest column")
    func builtInFitsTheGoal() async {
        LocalizationManager.shared.select("en")
        let least = SettingsShellWidth.narrowestColumn
        let keys = Set(
            await wellEnds(.builtIn, least: 10, scrolls: true, width: least)
        )
        #expect(keys.count == 1, "\(keys.sorted())")
        #expect(keys.allSatisfy { $0 < least - SettingsMetrics.paneInset })
    }

    /// A page that fits under a legacy scroller lays out at the
    /// width a showing scroller leaves, so its wells stand where a
    /// scrolling page's do; under an overlay scroller, at the full
    /// width. Both styles are forced, so either kind of host runs
    /// both.
    @Test("a fitting page keeps a legacy scroller's width")
    func fittingPageKeepsTheGutter() async {
        LocalizationManager.shared.select("en")
        let overlay = Set(
            await wellEnds(
                .personal,
                least: Self.apps,
                scrolls: false,
                style: .overlay
            )
        )
        let legacy = Set(
            await wellEnds(
                .personal,
                least: Self.apps,
                scrolls: false,
                style: .legacy
            )
        )
        #expect(overlay.count == 1 && legacy.count == 1)
        #expect(
            legacy.map { $0 + LegacyScrollerGutter.width } == Array(overlay),
            "legacy wells at \(legacy.sorted()), overlay \(overlay)"
        )
    }
}

/// A window at one pixel per point, CI's scale: a Retina Mac rounds
/// widths to half points and tells apart two that CI cannot (#4334).
private final class StandardScaleWindow: NSWindow {
    override var backingScaleFactor: CGFloat { 1 }
}

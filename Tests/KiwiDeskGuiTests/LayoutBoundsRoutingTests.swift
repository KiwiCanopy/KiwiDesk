import Foundation
import Testing

/// The second altitude of the bounds seam (#537). `visibleBounds`
/// (#531) answers *how big is the display*;
/// `TilingEngine.layoutBounds(on:)` answers *how big is the region
/// the layouts divide* — the display minus the Space Bar's strip
/// (#293). Anything that measures a layout span must read the
/// second, and four resize paths read the first raw: a delta over
/// a strip-inflated span understated every ratio nudge, and the
/// scrolling slot stored its points against the wrong length.
///
/// The sibling `VisibleBoundsRoutingTests` guards the layer below
/// (nobody bypasses the hook); this one guards nobody *consuming*
/// the hook where the region is meant. Both are needed: routing
/// through `visibleBounds` and then dividing by the whole display
/// satisfies that guard and is still the bug.
///
/// **The lens, not the list** — same shape as its sibling, for the
/// same reasons. The scan discovers every occurrence under
/// `Sources/KiwiDeskCore` and pins a per-file count, so a new raw
/// consumer in an unlisted file fails on arrival *and* a vanished
/// one in a listed file fails too (a count only the status quo can
/// meet is a guard that has stopped guarding). Whole target, not a
/// directory list: a directory filter is a second, unwritten
/// exemption axis.
///
/// The needle is the **bare** `visibleBounds`, never
/// `tiler.visibleBounds` — a §2.2 hard wrap between the receiver
/// and the member is `swift format`-blessed, so a qualified needle
/// would fail OPEN and stay invisible (the #531 review found
/// exactly that wrap hiding a call). Its two non-call sites, the
/// declaration and the seam, are allowlisted below.
///
/// Four open failure modes, none benign:
///
/// 1. A call reached through a new helper inside an allowlisted
///    file is invisible. Note the per-file count pins *addition*,
///    not *substitution*: swap the exempt call for
///    `layoutBounds(on:)` while adding one raw call for a span
///    helper and the count is unchanged and this stays green.
/// 2. `SourceScan.stripComments` cuts at the first `//`, so a
///    `//` inside a string literal preceding a call on that line
///    would erase it.
/// 3. **The two guards do not compose over each other's
///    allowlists.** A file exempted by `VisibleBoundsRoutingTests`
///    reaches `axVisibleFrame` directly and therefore names
///    `visibleBounds` zero times, so a span measured inside one of
///    those files is invisible to BOTH nets. That is the most
///    likely of the four, because those files already hold real
///    geometry (parking, bar strips, float re-anchor).
/// 4. Neither guard sees a bounds source that is neither symbol —
///    `NSScreen.visibleFrame`, a hand-built `CGRect`, a slot rect.
///    This asks "who may name `visibleBounds`", never "every span
///    consumer names `layoutBounds`"; a lens cannot ask the
///    latter.
@Suite("Layout-bounds routing", .tags(.census))
struct LayoutBoundsRoutingTests {
    private var coreRoot: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    /// Every file allowed to name `visibleBounds` — the raw
    /// display size — with today's exact count and the reason it
    /// is not reading the layout region. Keyed by path, so two
    /// same-named files cannot pool counts.
    ///
    /// **This map is the exemption list**; the prose in
    /// `ShelfGeometry` and state-and-layout-bounds.md point here
    /// instead of
    /// keeping a copy, because three prose copies of the sibling's
    /// list drifted apart on their first outing.
    private let allowed: [String: Int] = [
        // The hook's own declaration.
        "Tiling/TilingEngine.swift": 1,
        // The shelf's strips with every bar carved off, reserving or
        // not (#3062): a box a Maximize's fill is checked against,
        // never a span a window is laid in.
        "App/KiwiCore+ScreenCovering.swift": 1,
        // A containment box, not a span (#1161): whether a
        // placement lies past the screen's edge, which is what
        // the placement-bounce distrust keys on.
        "App/KiwiCore+FocusDistrust.swift": 1,
        // The `layoutBounds(on:)` seam — the one legitimate
        // consumer, and what every span reads through — and the
        // area clip it reads through (#3517): the declaration, an
        // unsplit Space's whole screen and the one clip every area
        // reader takes.
        "Tiling/TilingEngine+LayoutBounds.swift": 4,
        // The neighbor scan's own-screen rect (#878): adjacency
        // compares whole screens, so it measures NO span and
        // classifies NO midpoint, and reserving the bar strip
        // would falsely open an edge whose neighbor abuts the
        // strip's side. Its second read is the area's region
        // (#3517), the same unreserved frame clipped to the area,
        // which a Monocle follow fills like the whole screen.
        "Tiling/TilingEngine+Layout.swift": 2,
        // The float REGION (#1091). It measures no span and classifies no
        // midpoint — it is a containment box for a window the
        // layout never places, and the resize divides its delta
        // between two EDGES rather than over a span. And it must
        // follow PAINTED chrome for the same reason: it carves
        // the strips the bar managers actually drew, so routing
        // through `layoutBounds` would bound a float out of a
        // region no bar occupies whenever an empty bar is
        // suppressed. The float verbs' reach (#3163) is the same
        // derivation, carving a top strip alone.
        "App/KiwiCore+FloatRegion.swift": 1,
        // The traveler re-home (#1217), a float NET on the same
        // grounds: its destination is the display a floating
        // space renders on, a containment box for a window the
        // layout never places — no span, no midpoint — and the
        // render space's PAINTED strips are clamped inside the
        // net, so routing through `layoutBounds` would move a
        // traveler out of a region no bar occupies. It compares
        // this SIZE read against the TOPOLOGY seam's rects
        // (`allScreenBounds`), equal in production; a fixture
        // pinning one must pin the other in step.
        "App/KiwiCore+TravelerRehome.swift": 1,
        // The count stepper's cap (#1382) measures a span for the
        // Settings DRAFT, whose Space Bar may differ from the
        // live one `layoutBounds(on:)` reserves — so it takes the
        // raw size and reserves the draft's own strip through
        // `TilingSettings.layoutBounds(from:mode:on:pocketAtRest:)`,
        // the same seam one level down (`ScrollingColumnCapDoorTests`).
        "App/KiwiCore+ScrollingColumnCap.swift": 1,
        // The minimum-size readout (#3461) counts for the Settings
        // DRAFT on the same grounds: the raw size, the draft's own
        // strip reserved one level down.
        "App/KiwiCore+MinSizeFit.swift": 1,
        // A maximized window (#2448) fills the whole visible frame
        // because the shelf stands down while it shows, so the
        // strip `layoutBounds(on:)` reserves draws nothing there.
        // It lays out one window and divides no span.
        "Tiling/TilingEngine+Maximized.swift": 1,
        // Settings' Maximize lengths (#3460) read the frame that
        // `maximizedBounds` fills, on the same grounds as above.
        "App/KiwiCore+MaximizeRegion.swift": 1,
        // The look picker's card (#3719) maps the screen below the
        // menu bar, a containment box read for its top edge alone;
        // its region is `layoutBounds(on:for:settings:)`.
        "App/KiwiCore+LookCardDesk.swift": 1,
        // The resting shelves a card (#3777) or a picture (#4528)
        // draws measure their strips on the visible frame, as
        // `updateBars` does: the shelves are what the layout region
        // is carved from.
        "App/KiwiCore+RestingShelves.swift": 1,
        // The overview's bar picture (#4528) carries the frame its
        // strips were measured on, a containment box that places
        // them in the Space's picture.
        "App/KiwiCore+SpaceShelf.swift": 1,
        // The Space overview's picture (#4528) maps the Space's whole
        // area, a containment box; its slots come from the layout
        // pass, which reads `layoutBounds(on:)`.
        "App/KiwiCore+SpaceDesk.swift": 1,
    ]

    @Test("Only the allowlisted files read raw display bounds")
    func rawConsumersStayInsideTheAllowlist() throws {
        var counts: [String: Int] = [:]
        let root = coreRoot
        let prefix = root.path + "/"
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let hits = source.occurrences(of: "visibleBounds")
            guard hits > 0 else { continue }
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            counts[key, default: 0] += hits
        }
        for (file, count) in counts.sorted(by: { $0.key < $1.key }) {
            let unlisted =
                "\(file) names visibleBounds \(count) time(s); a "
                + "layout span reads tiler.layoutBounds(on:) so "
                + "the Space Bar's strip is reserved, or justify "
                + "and re-pin the count here"
            #expect(
                allowed[file] == count,
                Comment(rawValue: unlisted)
            )
        }
        // The inverse: a vanished call makes its entry
        // unfalsifiable. It is also what proves the scanner
        // reached real files — a mistyped root reds here instead
        // of passing vacuously.
        for (file, expected) in allowed {
            let vanished =
                "\(file) no longer names visibleBounds "
                + "\(expected) time(s) — drop or re-pin its "
                + "allowlist entry"
            #expect(
                counts[file] == expected,
                Comment(rawValue: vanished)
            )
        }
    }
}

import Foundation
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The Layout Defaults chooser strip (#2901): all six tiles fit a
/// full-width pane, a narrower one fades the end that cuts a tile,
/// and a Tab onto a tile scrolls it into view.
@Suite("Layout chooser strip")
struct LayoutStripTests {
    private static func squashed(_ file: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(file)
        return SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        ).split(whereSeparator: \.isWhitespace).joined()
    }

    /// The scroller's viewport at the widest pane: the content
    /// column less the pane insets, widened by the ring room the
    /// strip's negative padding gives back.
    private static var widestViewport: CGFloat {
        SettingsTheme.contentMaxWidth - 2 * SettingsMetrics.paneInset
            + 2 * LayoutStrip.ringRoom
    }

    private static func fades(offset: CGFloat, viewport: CGFloat)
        -> ShelfOverflow.Fades
    {
        LayoutStrip.run.fades(
            StripScroll(offset: offset, viewport: viewport)
        )
    }

    private static func followAnchor(
        index: Int,
        offset: CGFloat,
        viewport: CGFloat
    ) -> UnitPoint? {
        LayoutStrip.run.followAnchor(
            index: index,
            scroll: StripScroll(offset: offset, viewport: viewport)
        )
    }

    /// Six tiles outrun even the widest pane since the 720 pt
    /// column (#4152), so the cut tile's fade is the cue.
    @Test("the widest pane fades only the cut end")
    func widestFadesTheCut() {
        #expect(LayoutStrip.rowWidth > Self.widestViewport)
        let fades = Self.fades(
            offset: 0,
            viewport: Self.widestViewport
        )
        #expect(fades.leading == 0 && fades.trailing > 0)
    }

    @Test("a narrow strip fades only an end that cuts a tile")
    func fadesFollowTheOffset() {
        let viewport: CGFloat = 460
        let rest = Self.fades(offset: 0, viewport: viewport)
        #expect(rest.leading == 0 && rest.trailing > 0)
        let mid = Self.fades(offset: 200, viewport: viewport)
        #expect(mid.leading > 0 && mid.trailing > 0)
        let end = Self.fades(
            offset: LayoutStrip.rowWidth - viewport,
            viewport: viewport
        )
        #expect(end.leading > 0 && end.trailing == 0)
    }

    /// An edge in the gap cuts no tile, yet the next one is wholly
    /// hidden: the fade still shows, at either end.
    @Test("an edge in a gap still fades the hidden tile")
    func edgeInAGapFades() {
        let first = LayoutStrip.ringRoom + LayoutStrip.tileWidth
        let viewport = first + LayoutStrip.gap / 2
        let rest = Self.fades(offset: 0, viewport: viewport)
        #expect(rest.trailing > 0)
        let end = Self.fades(
            offset: LayoutStrip.rowWidth - viewport,
            viewport: viewport
        )
        #expect(end.leading > 0)
    }

    /// A Tab onto the first hidden tile lands it clear of the
    /// trailing fade, and one back onto the first clear of the
    /// leading fade.
    @Test("Tab focus lands a tile clear of the fade")
    func followClearsTheFade() throws {
        let viewport: CGFloat = 460
        let tile = LayoutStrip.tileWidth
        let margin = ShelfOverflow.followMargin(
            gap: LayoutStrip.gap,
            depth: LayoutStrip.depth,
            viewport: viewport
        )
        let ahead = try #require(
            Self.followAnchor(
                index: 3,
                offset: 0,
                viewport: viewport
            )
        )
        let lead = ahead.x * (viewport - tile)
        #expect(lead + tile <= viewport - margin + 0.5)
        let end = LayoutStrip.rowWidth - viewport
        let back = try #require(
            Self.followAnchor(
                index: 1,
                offset: end,
                viewport: viewport
            )
        )
        #expect(back.x * (viewport - tile) >= margin - 0.5)
        // Back to the first tile, the ring room stays in view.
        let first = try #require(
            Self.followAnchor(index: 0, offset: end, viewport: viewport)
        )
        #expect(
            abs(first.x * (viewport - tile) - LayoutStrip.ringRoom) < 0.5
        )
        // A tile already clear asks for no scroll.
        let clear = Self.followAnchor(
            index: 0,
            offset: 0,
            viewport: viewport
        )
        #expect(clear == nil)
    }

    @Test("the strip takes the container and follows Tab focus")
    func wiring() throws {
        let strip = try Self.squashed(
            "Sources/KiwiDesk/Settings/Components/Layouts/"
                + "LayoutStrip.swift"
        )
        #expect(
            strip.contains("SidewaysStrip(run:Self.run,followed:followed)")
        )
        #expect(strip.contains(".focused($focused,equals:mode)"))
        #expect(strip.contains(".id(mode)"))
        #expect(
            strip.contains(
                "LayoutMode.placementTabs.firstIndex(of:mode)"
            )
        )
        #expect(
            strip.contains(
                "lettarget=Self.target(mode,"
                    + "request:(followed?.request??0)+1)"
                    + "else{return}followed=target"
            )
        )
        // The three that ask: a pick, a Tab, and a hit
        // on the layout already picked (#4152 ▸ lane 7).
        #expect(
            strip.contains(
                ".onChange(of:selection){_,modein"
                    + "follow(mode)}"
            )
        )
        #expect(
            strip.contains(
                ".onChange(of:focused){_,modeiniflet"
                    + "mode{follow(mode)}}"
            )
        )
        #expect(
            strip.contains(
                ".onChange(of:revealTarget){_,targetiniftarget!=nil"
                    + "{follow(selection)}}"
            )
        )
        #expect(
            strip.contains("schematic(mode).padding(Self.platePadding)")
        )
        #expect(
            strip.contains(
                ".padding(Self.chromePadding)"
                    + ".frame(width:Self.tileWidth)"
            )
        )
        // The run carries the ring room and the strip draws it, so a
        // host has one place to say it.
        let metrics = try Self.squashed(
            "Sources/KiwiDesk/Settings/Components/Layouts/"
                + "LayoutStrip+Metrics.swift"
        )
        #expect(metrics.contains("endRoom:ringRoom"))
        #expect(!strip.contains("ringRoom"))
    }

    @Test("the thumbnail is drawn at the strip's scale")
    func schematicIsScaled() throws {
        let metrics = try Self.squashed(
            "Sources/KiwiDesk/Settings/Components/Layouts/"
                + "LayoutStrip+Metrics.swift"
        )
        #expect(
            metrics.contains(
                ".scaleEffect(factor).frame(width:Self.schematicWidth,"
                    + "height:Self.depth)"
            )
        )
    }
}

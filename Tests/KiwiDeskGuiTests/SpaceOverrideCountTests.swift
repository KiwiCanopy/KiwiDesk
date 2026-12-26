import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// How many settings a Space overrides, the N of its editor's header
/// (#794): `TilingSettings.overrideFieldCount(_:for:)`, read directly
/// over settings built here, and one needle for the header's render.
@Suite("Space override count")
struct SpaceOverrideCountTests {
    private func count(
        _ mode: LayoutMode,
        _ settings: TilingSettings = TilingSettings()
    ) -> Int {
        settings.overrideFieldCount(mode, for: "1")
    }

    @Test("a Space with no overrides counts zero")
    func cleanSpaceCountsZero() {
        for mode in LayoutMode.allCases {
            #expect(
                count(mode) == 0,
                Comment(
                    rawValue:
                        "\(mode) reported an override on a "
                        + "Space that sets none"
                )
            )
        }
    }

    /// One overridden field counts one — and the count follows
    /// the ACTIVE layout, so an override stored for a layout the
    /// Space is not using is not a departure from what it draws.
    @Test("the count follows the active layout's overrides")
    func countIsPerActiveLayout() {
        var settings = TilingSettings()
        var override = StackOverride()
        override.masterCount = settings.stack.masterCount + 2
        settings.stack.override["1"] = override
        #expect(count(.stack, settings) >= 1)
        // Stored for Stack, so not in force on a BSP Space.
        #expect(count(.bsp, settings) == 0)
    }

    /// Two set fields count two — the count is per FIELD, not
    /// per layout, so an override struct carrying two values is
    /// two settings rather than one changed subtree.
    @Test("two overridden fields count two")
    func leavesAreCountedIndividually() {
        var settings = TilingSettings()
        var override = StackOverride()
        override.masterCount = settings.stack.masterCount + 1
        override.masterRatio = settings.stack.masterRatio / 2
        settings.stack.override["1"] = override
        #expect(count(.stack, settings) == 2)
    }

    /// Floating has no layout overrides to count, whatever is stored
    /// for another layout.
    @Test("Floating never reports an override")
    func floatingCountsZero() {
        var settings = TilingSettings()
        var override = StackOverride()
        override.masterCount = settings.stack.masterCount + 3
        settings.stack.override["1"] = override
        #expect(count(.floating, settings) == 0)
    }

    /// Sweeps `allCases`: Scrolling encodes as `scroll`, so a count
    /// that looked its settings up by the case's name missed it alone.
    @Test("every layout's overrides are counted")
    func everyLayoutCounts() {
        for mode in LayoutMode.allCases where mode != .floating {
            var settings = TilingSettings()
            let before = settings
            apply(anOverrideFor: mode, to: &settings)
            #expect(
                settings != before,
                Comment(
                    rawValue: "\(mode) fixture set nothing"
                )
            )
            #expect(
                count(mode, settings) >= 1,
                Comment(
                    rawValue:
                        "\(mode) overrides went uncounted — its "
                        + "encoded subtree is not being found"
                )
            )
        }
    }

    /// One sparse override per layout, set through each layout's
    /// own override struct.
    private func apply(
        anOverrideFor mode: LayoutMode,
        to settings: inout TilingSettings
    ) {
        switch mode {
        case .bsp:
            var o = BspOverride()
            o.splitRatioH = settings.bsp.splitRatioH / 2
            settings.bsp.override["1"] = o
        case .stack:
            var o = StackOverride()
            o.masterCount = settings.stack.masterCount + 1
            settings.stack.override["1"] = o
        case .scrolling:
            var o = ScrollingOverride()
            o.anchor =
                settings.scrolling.anchor == .center
                ? .start : .center
            settings.scrolling.override["1"] = o
        case .monocle:
            var o = MonocleOverride()
            o.orientation =
                settings.monocle.orientation == .horizontal
                ? .vertical : .horizontal
            settings.monocle.override["1"] = o
        case .grid:
            var o = GridOverride()
            o.columns = settings.grid.columns + 1
            settings.grid.override["1"] = o
        case .track:
            var o = TrackOverride()
            o.limit = settings.track.limit + 1
            settings.track.override["1"] = o
        case .floating:
            break
        }
    }

    /// The editor's header renders that count, as bound and with no
    /// arithmetic on it.
    @Test("the header renders the count")
    func headerRendersTheCount() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Sections/"
                    + "SpacesSection+Overrides.swift"
            )
        let header = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        .filter { !$0.isWhitespace }
        #expect(header.count > 1000, "the scan read the header")
        // The stripped call site is exactly this. An earlier
        // draft also offered a bare `overrideFieldCount(`
        // disjunct, which any mention anywhere in the file
        // satisfied (re-review, 2026-08-16).
        #expect(
            header.contains("overrideFieldCount(mode,for:space)"),
            Comment(
                rawValue:
                    "the editor's header stopped reading "
                    + "overrideFieldCount — its N and the "
                    + "panel's caption can now disagree"
            )
        )
        // The header must not do arithmetic ON that seam either:
        // a scaled or offset render disagrees with the caption
        // while still 'reading' it.
        // …and nothing does arithmetic ON it. Any operator, not
        // just `*`: a `+ 1` or `/ 2` disagrees with the caption
        // exactly as loudly.
        // One call, so a second one with arithmetic cannot hide
        // behind a clean first; both neighbours, the left one past
        // the receiver chain, so a factor on either side reds.
        let call = "overrideFieldCount(mode,for:space)"
        #expect(header.occurrences(of: call) == 1)
        let at = try #require(header.range(of: call))
        let receiver = header[..<at.lowerBound].reversed().prefix {
            $0.isLetter || $0.isNumber || $0 == "." || $0 == "_"
        }
        let before = header[..<at.lowerBound]
            .dropLast(receiver.count).last
        let after = header[at.upperBound...].first
        for neighbour in [before, after] {
            #expect(
                neighbour.map { !"*+-/".contains($0) } ?? true,
                Comment(
                    rawValue:
                        "the header does arithmetic on the count "
                        + "it shares with the caption"
                )
            )
        }
        // The result is bound once and rendered as bound, so no
        // arithmetic waits at its use either.
        #expect(header.contains("letset=model.config.settings." + call))
        #expect(header.contains("\"%1$dof%2$dset\",set,capacity)"))
    }

    /// A ticked-but-unchanged override still counts. This is the
    /// exact shape that made the two numbers disagree — the
    /// checkbox seeds the global value, so the field is SET and
    /// nothing DIFFERS.
    @Test("a ticked override counts before it is changed")
    func seededOverrideCounts() {
        var settings = TilingSettings()
        var override = StackOverride()
        // Seeded with the global, the way `overrideToggle` does.
        override.masterCount = settings.stack.masterCount
        settings.stack.override["1"] = override
        #expect(count(.stack, settings) == 1)
    }
}

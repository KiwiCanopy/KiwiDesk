import Foundation
import Testing

/// The production wirings of the placement-bounce distrust
/// (#1161) that no unit fixture reaches — the
/// `FollowFocusSeamTests` shape.
///
/// `PlacementBounceTests` holds what the ledger and the verdict
/// DO. What it cannot see: a placement LEAF that stops stamping
/// (an animated pan stamps at `applyFrame`'s top, and the
/// fixture's instant retile is stamped by `setFrame` either
/// way), a second leaf that bypasses both, the re-assert raise
/// (`eventLoop.element(for:)` is nil under `makeTestCore`, so
/// the state half is all a fixture proves), and the handler
/// consulting the verdict at all.
@Suite("The placement-bounce distrust stays wired (#1161)", .tags(.census))
struct PlacementBounceSeamTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )
    private static let core = root.appendingPathComponent(
        "Sources/KiwiDeskCore"
    )

    /// needle → the files that may carry it, each exactly once.
    private static let wirings: [(String, [String])] = [
        // The two placement leaves every placer goes through:
        // one animated apply, one instant apply. A third leaf
        // would place without stamping — the quit teardown's
        // direct `WindowControl.setFrame` is the ruled exception,
        // the app being on its way out. The animated leaf also
        // holds the Reduce Motion gate (#4015): a second caller
        // would play motion under it.
        ("animation.animate(", ["TilingEngine+Layout.swift"]),
        ("applier.applyInstant(", ["TilingEngine+Layout.swift"]),
        // The one stamp, in the leaves' shared `noteWrite` (#4017)
        // — generic, so a stamp spelled anywhere else is a second
        // site rather than invisible; the distrust goes through the
        // ledger's bounded `renew` door, never a stamp, or the chain
        // of renewals has no end.
        ("placements.stamp(", ["TilingEngine+Layout.swift"]),
        ("placements.renew(", ["KiwiCore+PlacementBounce.swift"]),
        // The one focus command path records the window it left;
        // a second recorder would double the trade's reach.
        ("placements.noteDisplaced(", ["KiwiCore+FocusRaise.swift"]),
        // The handler consults the verdict once and answers once.
        ("placementBounce(id, now:", ["KiwiCore+FocusEvents.swift"]),
        (
            "reassertAgainstPlacementBounce(",
            ["KiwiCore+FocusEvents.swift", "KiwiCore+PlacementBounce.swift"]
        ),
        // The self ledger's one minter is what `raiseWindow` and
        // Jump's full-screen raise (#2939) stamp through.
        (
            "stampSelfRaise(",
            [
                "KiwiCore+ClickProvenance.swift",
                "KiwiCore+FocusRaise.swift",
                "KiwiCore+JumpFullScreen.swift",
            ]
        ),
    ]

    @Test("each wiring exists exactly once per named file")
    func wiringsAreSingular() throws {
        for (needle, files) in Self.wirings {
            let sites = try SourceScan.identifierSites(
                of: needle,
                under: Self.core
            )
            let found = sites.map(\.file.lastPathComponent)
            #expect(
                sites.count == files.count
                    && Set(found) == Set(files),
                """
                expected `\(needle)` once in each of \
                \(files.joined(separator: ", ")), found \
                \(sites.map(\.site).joined(separator: ", "))
                """
            )
        }
    }

    /// Each placement leaf notes its write in its OWN body, once,
    /// and the note stamps: the census above counts one stamp,
    /// which a leaf that skipped `noteWrite` would still satisfy.
    /// `applyFrame`'s instant branch takes the unnoted write, never
    /// `setFrame`, which would note it twice (#4017).
    @Test("each placement leaf stamps once")
    func eachLeafStamps() throws {
        let file = Self.core.appendingPathComponent(
            "Tiling/TilingEngine+Layout.swift"
        )
        let source = SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        for leaf in ["func applyFrame(", "func setFrame("] {
            let body = SourceScan.declarationBody(
                after: leaf,
                in: source
            )
            let notes = body?.components(separatedBy: "noteWrite(").count
            #expect(notes == 2, "\(leaf) notes \((notes ?? 1) - 1)")
        }
        let apply = SourceScan.declarationBody(
            after: "func applyFrame(",
            in: source
        )
        #expect(apply?.contains("setFrame(") == false)
        let note = SourceScan.declarationBody(
            after: "func noteWrite(",
            in: source
        )
        #expect(note?.contains("placements.stamp(") == true)
    }

    /// The self ledger has one MINTER: `stampSelfRaise`. A raise
    /// assigning the dictionary beside it would skip the prune
    /// with nothing red. Write sites are counted over
    /// comment-stripped source: the minter's prune and stamp, the
    /// gone clear, the rekey's remove and retarget.
    @Test("the self ledger's write sites are the ruled ones")
    func selfLedgerWriteSites() throws {
        let allowed: [String: Int] = [
            "KiwiCore+ClickProvenance.swift": 2,
            "KiwiCore+CloseReturnRestack.swift": 1,
            "KiwiCore+RekeyEvent.swift": 2,
            "KiwiCore.swift": 1,
        ]
        let pattern =
            #"selfRaiseStamps(\[(?:[^\[\]]|\[[^\[\]]*\])*\])?"#
            + #"\s*(=(?!=)|\.(removeValue|"#
            + #"updateValue|removeAll|merge|filter\b.*\)\s*$)|:)"#
        let writes = try NSRegularExpression(pattern: pattern)
        var found: [String: Int] = [:]
        for url in try SourceScan.censusSources(
            under: Self.core
        ) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            let range = NSRange(
                source.startIndex...,
                in: source
            )
            let count = writes.numberOfMatches(
                in: source,
                range: range
            )
            if count > 0 { found[url.lastPathComponent] = count }
        }
        #expect(found == allowed, "found \(found)")
    }

    /// The re-assert is a RAISE, not a state-only revert: a
    /// placement bounce has no sequence whose closing re-assert
    /// would put OS focus back (docs/design-decisions.md).
    @Test("the re-assert raises the intended window")
    func reassertRaises() throws {
        let file = Self.core.appendingPathComponent(
            "App/KiwiCore+PlacementBounce.swift"
        )
        let source = SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        let body = SourceScan.declarationBody(
            after: "func reassertAgainstPlacementBounce(",
            in: source
        )
        #expect(body?.contains("reassertOverReport(") == true)
        let door = SourceScan.declarationBody(
            after: "func reassertOverReport(",
            in: SourceScan.stripComments(
                try String(
                    contentsOf: Self.core.appendingPathComponent(
                        "Commands/KiwiCore+RaiseHandBack+Restore.swift"
                    ),
                    encoding: .utf8
                )
            )
        )
        #expect(door?.contains("AXHelper.raise(") == true)
    }
}

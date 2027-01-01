import Foundation
import Testing

/// A ring's re-stack is AppKit's order, a synchronous WindowServer
/// round trip that stalls a Space switch under GPU load (#1925,
/// #1962), so who may order a ring is a census, not prose: a new
/// trigger is a new round trip and owes its ruling here. And the
/// SkyLight orders WindowServer ignores for an AppKit panel stay
/// unresolved in both trees, so the no-op cannot return as an
/// optimisation (borders-ring-panel.md).
@Suite("Border ring order census (#1962)", .tags(.census))
struct BorderOrderCensusTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// File → its `order(relativeTo:` call sites and why each may
    /// order a ring.
    static let allowed: [String: (count: Int, why: String)] = [
        "BorderOverlay.swift": (
            2,
            "the forwarding order and the unhide's restore of "
                + "visibility"
        ),
        "BorderManager+Sync.swift": (
            1,
            "sync, gated by `ordersOverlay`: needsOrder, a settle "
                + "pass or no WindowServer stream"
        ),
        "BorderManager+WindowServer.swift": (
            1,
            "the watch's restack phase: the WindowServer reorder "
                + "and unhide events (#2275)"
        ),
        "BorderManager+DeadEnd.swift": (1, "the transient dead-end ring"),
    ]

    @Test("only the ruled sites order a ring")
    func orderSitesAreCensused() throws {
        let sites = try SourceScan.identifierSites(
            of: "order(relativeTo:",
            under: Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        )
        var counts: [String: Int] = [:]
        for site in sites {
            counts[site.file.lastPathComponent, default: 0] += 1
        }
        #expect(
            counts == Self.allowed.mapValues(\.count),
            "found \(sites.map(\.site))"
        )
    }

    /// A sticky mark's stack is the same round trip (#2026): its
    /// callers are the sync behind `ordersOverlay` and the
    /// WindowServer reorder events' `reassert`, beside the one
    /// definition in the overlay. The overflow mark (#2235) takes
    /// the same three: its sync, its `reassert`, its definition.
    @Test("only the ruled sites stack a sticky or overflow mark")
    func markOrderSitesAreCensused() throws {
        let sites = try SourceScan.identifierSites(
            of: "order()",
            under: Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        )
        #expect(
            sites.map(\.file.lastPathComponent).sorted() == [
                "OverflowMarkManager.swift", "OverflowMarkManager.swift",
                "OverflowMarkOverlay.swift",
                "StickyMarkManager.swift", "StickyMarkManager.swift",
                "StickyMarkOverlay.swift",
            ],
            "found \(sites.map(\.site))"
        )
    }

    /// The watch's restack fan-out orders every overlay of a window,
    /// so a caller beside the reorder event is a round trip per
    /// consumer on the switch path: the float raise's landing
    /// (#2284), and while KiwiVision is on each float's own landing,
    /// so the plate dims it at once (#2103).
    @Test("only the ruled sites take the watch's restack door")
    func watchRestackSitesAreCensused() throws {
        let sites = try SourceScan.identifierSites(
            of: "windowServer.restack(",
            under: Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        )
        #expect(
            sites.map(\.file.lastPathComponent).sorted()
                == ["KiwiCore+Vision.swift", "KiwiCore+ZOrderFloats.swift"],
            "found \(sites.map(\.site))"
        )
    }

    /// A KiwiVision plate's stack is the same round trip, one per
    /// screen (#2103): the sync, gated by the ring's own
    /// `ordersOverlay`, and the target's restack after its reorder
    /// event both order through the manager's one door.
    @Test("only the ruled sites stack a KiwiVision plate")
    func plateOrderSitesAreCensused() throws {
        // Two triggers reach the manager's one ordering door: the
        // sync and the restack.
        let triggers = try SourceScan.identifierSites(
            of: "order(plate,",
            under: Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        )
        #expect(
            triggers.map(\.file.lastPathComponent)
                == ["VisionManager.swift", "VisionManager.swift"],
            "found \(triggers.map(\.site))"
        )
        // The door orders below, or — while a lens holds the target
        // (#2103 ruling 12) — above.
        for needle in ["order(below:", "order(above:"] {
            let sites = try SourceScan.identifierSites(
                of: needle,
                under: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore"
                )
            )
            #expect(
                sites.map(\.file.lastPathComponent)
                    == ["VisionManager.swift"],
                "found \(sites.map(\.site))"
            )
        }
        // The plate restacks AFTER the ring's own order — the
        // watch's consumer order, held by `WindowServerWatchTests`
        // ▸ `phaseOrder`, or the ring lands under the plate — and
        // its restack hook is the one the core connects.
        let wiring = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+WindowServer.swift"
            )
        ).filter { !$0.isWhitespace }
        #expect(
            wiring.contains(
                "restack:{[weakself]idinself?.visionWindowRestacked(id)}"
            )
        )
        // The stand-down is the shelf's, which no maximize reaches,
        // filed by the one bar refresh, never a read of the plate's
        // own (#3061, #3346).
        let shelf = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
            )
        )
        #expect(shelf.contains("noteVisionStandDown(standingDown)"))
        let vision = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+Vision.swift"
            )
        )
        #expect(!vision.contains("shelfStandsDown("))
    }

    /// A cell plate's stack is the same round trip (#3808): one
    /// ordering door, reached by a new or changed plate's sync, by
    /// a play's start, and by an opening's landing, which drops the
    /// plate back from under the shelf; never by every retile.
    @Test("only the ruled sites stack a cell plate")
    func cellPlateOrderSitesAreCensused() throws {
        let overlay = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/Borders/CellPlateOverlay.swift"
            )
        )
        func count(_ needle: String) -> Int {
            overlay.components(separatedBy: needle).count - 1
        }
        // The seam's default, and its one call, in `show` (#4586).
        #expect(count(".order(") == 1)
        #expect(count("orderPanel(") == 1)
        #expect(count("private func show(") == 1)
        // The play's two starts — a cover with its window, an
        // opening under the shelf — the sync behind its gate, and
        // the landing of an opening that keeps its plate.
        #expect(count("show(panel, over: id)") == 1)
        #expect(count("show(panel, over: id, front: true)") == 1)
        #expect(count("show(plate.panel,") == 2)
        #expect(
            overlay.contains(
                "if needsOrder { show(plate.panel, over: spec.window) }"
            )
        )
        #expect(
            overlay.contains(
                "if plate.panel.level != .normal {"
                    + " show(plate.panel, over: id) }"
            )
        )
        // The level is written in the door and at `make` alone,
        // read without whitespace so no spacing hides a third, and
        // an opening stands under the shelf, never on it. Trade: a
        // compound assignment (`+=`) still passes unseen.
        let squashed = overlay.filter { !$0.isWhitespace }
        #expect(squashed.components(separatedBy: ".level=").count == 3)
        #expect(
            overlay.contains(
                "panel.level = front ? BarPanel.belowShelf : .normal"
            )
        )
    }

    /// The #1959 hold is armed in one door, the switch's own
    /// retile, which knows whether the switch un-parks its anchor;
    /// a second switch path arming its own would hold a ring with
    /// nothing to arrive (borders-ring-panel.md).
    @Test("one door arms the ring's arrival hold")
    func arrivalHoldHasOneDoor() throws {
        let sites = try SourceScan.identifierSites(
            of: "holdArrival(of:",
            under: Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        )
        #expect(
            sites.map(\.file.lastPathComponent)
                == ["KiwiCore+SpaceTransition.swift"],
            "found \(sites.map(\.site))"
        )
    }

    @Test("no SkyLight window order is resolved")
    func noSkyLightOrder() throws {
        var files: [URL] = []
        for tree in ["Sources", "Tests"] {
            files += try SourceScan.censusSources(
                under: Self.root.appendingPathComponent(tree)
            )
        }
        #expect(files.count > 500)
        var hits: [String] = []
        for file in files
        where file.lastPathComponent != "BorderOrderCensusTests.swift" {
            let text = try SourceScan.strippedSource(at: file)
            for name in ["SLSTransactionOrderWindow", "SLSOrderWindow"]
            where text.contains(name) {
                hits.append("\(file.lastPathComponent): \(name)")
            }
        }
        #expect(hits.isEmpty, "found \(hits)")
    }
}

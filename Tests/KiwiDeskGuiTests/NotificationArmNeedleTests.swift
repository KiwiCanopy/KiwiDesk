import Foundation
import Testing

/// Three facts about the notification arms no behavior suite can
/// reach (#1088). Here because `SourceScan` lives in the GUI
/// test target (AGENTS.md §1).
///
/// The #160 float recheck: its next read is
/// `FloatDetection.shouldFloat(element:…)`, a direct AX call
/// and not an injected seam, so a fabricated element answers
/// it either way. A presence-and-position scan pins that the
/// recheck runs in the title arm's DELIVERY, after the read,
/// and not at receipt — moved back to receipt it would run on
/// the main actor for every title notification of a
/// titled-rule app, which is the storm this route exists to
/// take off that thread.
///
/// The blocking id read: every arm resolves through
/// `EventLoop+WindowIDResolution`, whose fallback is the
/// `resolveWindowID` seam. A direct `AXHelper.windowID(` spelled
/// in an arm re-enters the round-trip with every route suite
/// green, because those suites inject the seam and never see a
/// call beside it — and so does a direct `resolveWindowID(`
/// call, which the route suites' log-line channel cannot see
/// either (guard-prover, 2026-09-22). The scan covers the WHOLE
/// `Events/` tree, and the two `allowed` maps are the one copy
/// of who may spell each — pinned by exact count so a site
/// added to one of those files reds too.
///
/// The commanded-focus stamp: `deliverFocusReport` drops a
/// report older than `lastCommandedFocus`, which
/// `KiwiCore.focusWindow` writes — a deleted write leaves the
/// drop dead with `FocusArmDeliveryTests` green, since that
/// suite sets the stamp by hand. Position is pinned too: ahead
/// of the #1345 refusal the stamp would fire on a REFUSED
/// command, and without the same-target predicate on the
/// z-order closing re-asserts, dropping a click in flight.
@Suite("Notification arm needles (#1088)")
struct NotificationArmNeedleTests {
    private static let idRead = "AXHelper.windowID("
    private static let seamRead = "resolveWindowID("
    private static let titleRead = "AXHelper.title("
    /// Files under `Events/` that read a title OFF the main actor.
    /// None: the reconcile's list read asks it for the float rules
    /// through `WindowFacts.read` (#1933, #1883), outside `Events/`.
    /// A title read anywhere under `Events/` runs on the main actor.
    private static let offMainTitleReaders: Set<String> = []

    /// Files under `Events/` that may spell the id read, with
    /// the count each may carry.
    private static let allowed: [String: Int] = [
        // The seam's production default.
        "EventLoop.swift": 1,
        // The create-time policy classification, ahead of any
        // registration the map could answer from.
        "EventLoop+WindowPolicy.swift": 2,
        // The one AX focused-window read (#1322, #1785), which
        // `appActivated` takes off the main actor through
        // `requestFocusedWindowID(pid:then:)` (#1930).
        "EventLoop+ShadowWindows.swift": 1,
    ]

    /// Files under `Events/` that may call the seam directly.
    private static let allowedSeam: [String: Int] = [
        // The resolver's one fallback (`askWindowID`).
        "EventLoop+WindowIDResolution.swift": 1,
        // The reconcile loop's per-listed-window read, routed
        // through the seam so `HiddenAppWindowTests` can state
        // what the app lists (the seam's own docstring).
        "EventLoop+Reconcile.swift": 1,
        // The visible-panel scan's button reader (#2344): no
        // notification arm, so it asks without the `notify:` line,
        // and only for an element the tracked map cannot name.
        "EventLoop+PanelButton.swift": 1,
    ]

    private static func count(_ needle: String, in source: String)
        -> Int
    {
        source.components(separatedBy: needle).count - 1
    }

    /// Every Swift file under `Events/`, subdirectories included,
    /// so an arm homed one level down is scanned too.
    private static func eventsFiles() throws -> [URL] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Events")
        let walker = try #require(
            FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: nil
            )
        )
        return walker.compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    @Test("The #160 recheck runs at the title arm's delivery")
    func floatRecheckRunsAtDelivery() throws {
        let delivery = try SourceScan.functionBody(
            of: "deliverTitleReport",
            in: "EventLoop+TitleReport.swift",
            under: "Events"
        )
        try #require(!delivery.isEmpty)
        let emit = try #require(
            delivery.range(of: ".windowTitleChanged(")
        )
        let gate = try #require(delivery.range(of: "hasTitleRule("))
        let recheck = try #require(delivery.range(of: "recheckFloat("))
        #expect(emit.lowerBound < gate.lowerBound)
        #expect(gate.lowerBound < recheck.lowerBound)
        let receipt = try SourceScan.functionBody(
            of: "handleTitleChanged",
            in: "EventLoop+TitleReport.swift",
            under: "Events"
        )
        try #require(!receipt.isEmpty)
        #expect(!receipt.contains("recheckFloat("))
        #expect(receipt.contains("requestTitle("))
    }

    @Test("No file under Events spells the blocking reads uncensused")
    func eventsNeverSpellTheBlockingReads() throws {
        let files = try Self.eventsFiles()
        #expect(files.count >= 20, "scanned \(files.count) files")
        var seen: Set<String> = []
        var seenSeam: Set<String> = []
        for url in files {
            let name = url.lastPathComponent
            let source = try SourceScan.strippedSource(at: url)
            try #require(!source.isEmpty, "\(name) read empty")
            let ids = Self.count(Self.idRead, in: source)
            let expected = Self.allowed[name] ?? 0
            #expect(
                ids == expected,
                "\(name) spells \(Self.idRead) \(ids)×, allowed \(expected)"
            )
            if ids > 0 { seen.insert(name) }
            let seam = Self.count(Self.seamRead, in: source)
            let expectedSeam = Self.allowedSeam[name] ?? 0
            let seamNote: Comment =
                "\(name) calls the seam \(seam)×, allowed \(expectedSeam)"
            #expect(seam == expectedSeam, seamNote)
            if seam > 0 { seenSeam.insert(name) }
            let ruled = Self.offMainTitleReaders.contains(name)
            #expect(
                ruled == source.contains(Self.titleRead),
                ruled
                    ? "\(name) no longer reads a title: drop its entry"
                    : "\(name) reads the title on the main actor"
            )
        }
        // Every allowed entry still exists, or a map is stale.
        #expect(seen == Set(Self.allowed.keys), "allowed map: \(seen)")
        #expect(
            seenSeam == Set(Self.allowedSeam.keys),
            "allowedSeam map: \(seenSeam)"
        )
    }

    @Test("The focus command stamps the loop")
    func focusCommandStampsTheLoop() throws {
        let body = try SourceScan.functionBody(
            of: "focusWindow",
            in: "KiwiCore+FocusRaise.swift",
            under: "Commands"
        )
        try #require(!body.isEmpty)
        let refusal = try #require(
            body.range(of: "raiseCrossesDesktops(id)")
        )
        let note = try #require(body.range(of: "noteCommandedFocus("))
        #expect(refusal.lowerBound < note.lowerBound)
        // The stamp lives in the one door every command takes (#3859).
        let door = try SourceScan.functionBody(
            of: "noteCommandedFocus",
            in: "KiwiCore+RaiseHandBack+AnchorFocus.swift",
            under: "Commands"
        )
        let predicate = try #require(
            door.range(of: "if (leaving ?? activeSpace?.focused) != id {")
        )
        let stamp = try #require(
            door.range(of: "eventLoop.lastCommandedFocus = .now")
        )
        #expect(predicate.lowerBound < stamp.lowerBound)
        #expect(
            door.distance(
                from: predicate.upperBound,
                to: stamp.lowerBound
            ) < 20
        )
        let delivery = try SourceScan.functionBody(
            of: "deliverFocusReport",
            in: "EventLoop+FocusReport.swift",
            under: "Events"
        )
        try #require(!delivery.isEmpty)
        // The drop is one predicate (#1930), which every delivery
        // that judges a stale report asks.
        #expect(delivery.contains("!reportOutdated(since: requested)"))
        let staleness = try SourceScan.functionBody(
            of: "reportOutdated",
            in: "EventLoop+FocusReport.swift",
            under: "Events"
        )
        #expect(staleness.contains("focusCommanded(since: requested)"))
        #expect(staleness.contains("desktopTookKey.map { requested < $0 }"))
        for (function, file) in [
            ("handleFocusedWindowChanged", "EventLoop+FocusReport.swift"),
            ("deliverActivationFocus", "EventLoop+ActivationFocus.swift"),
        ] {
            let body = try SourceScan.functionBody(
                of: function,
                in: file,
                under: "Events"
            )
            #expect(
                body.contains("!reportOutdated(since: requested)"),
                "\(function) does not ask the predicate"
            )
        }
    }
}

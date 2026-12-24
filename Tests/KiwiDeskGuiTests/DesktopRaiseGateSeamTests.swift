import Foundation
import Testing

/// The Desktop raise gate's site census (#1345): every Core file
/// that spells an activating raise (`AXHelper.raise(` or
/// `AXHelper.activateThenRaise(`) also spells the compositor gate,
/// save the ruled ones that pass it on purpose, and the set of such
/// files is the ruled one — a new raise site joins the census AND
/// asks the gate, or it is the bounce again. Comment-stripped substrings:
/// a gate spelled in an unrelated function of the same file
/// satisfies this scan, which the behavior suites
/// (`DesktopRaiseGateTests`, `DesktopRaiseGateArmTests`) are
/// there to catch. Here because `SourceScan` scans both trees
/// (AGENTS.md §1).
@Suite("Desktop raise gate site census (#1345)", .tags(.census))
struct DesktopRaiseGateSeamTests {
    private static let core = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDeskCore")

    /// The files that may spell the activating raise.
    private static let allowed: Set<String> = [
        "KiwiCore+FocusRaise.swift",
        // The distrusts' one re-assert door (#3857).
        "KiwiCore+RaiseHandBack+Restore.swift",
        "KiwiCore+AccessibilityReturn.swift",
    ]

    /// The activating raises, both orders (#496, #2939).
    private static let raises = [
        "AXHelper.raise(",
        "AXHelper.activateThenRaise(",
    ]

    /// The files whose ordered raise passes the gate on purpose,
    /// each with its ruling: Jump's full-screen seam default, which
    /// only Jump's arm calls (#2939; `JumpFullScreenSeamTests` holds
    /// the one spelling).
    private static let passesOnPurpose: Set<String> = [
        "KiwiCore+LaunchRestore.swift"
    ]

    /// Either spelling of the gate's consult.
    private static let gates = [
        "raiseCrossesDesktops(",
        "reassertCrossesDesktops(",
    ]

    @Test("every activating raise site is the ruled one and asks the gate")
    func raiseSitesAskTheGate() throws {
        var found: Set<String> = []
        var ungated: [String] = []
        for url in try SourceScan.censusSources(
            under: Self.core
        ) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            guard Self.raises.contains(where: source.contains)
            else { continue }
            found.insert(url.lastPathComponent)
            // The exemption is the ordered raise's alone: a file
            // spelling `AXHelper.raise(` asks the gate wherever it is.
            let exempt =
                Self.passesOnPurpose.contains(url.lastPathComponent)
                && !source.contains("AXHelper.raise(")
            if !exempt, !Self.gates.contains(where: source.contains) {
                ungated.append(url.lastPathComponent)
            }
        }
        // Fail-shut: an empty walk found nothing to scan.
        try #require(!found.isEmpty)
        #expect(
            found == Self.allowed.union(Self.passesOnPurpose),
            "found \(found)"
        )
        #expect(ungated.isEmpty, "ungated \(ungated)")
    }

    /// The raw read lives behind the seam's default alone
    /// (`DesktopCensusSeamTests`' shape): a second direct caller
    /// would reach the live WindowServer from every driven test.
    @Test("the raw on-screen read has one home, the seam's default")
    func rawReadHasOneHome() throws {
        let sites = try SourceScan.identifierSites(
            of: "FloatDetection.isOnScreen",
            under: Self.core
        )
        #expect(
            sites.map(\.file.lastPathComponent) == ["KiwiCore.swift"],
            .init(
                rawValue: "found "
                    + sites.map(\.site).joined(separator: ", ")
            )
        )
    }

    /// The gate itself has one home, reading BOTH compositor
    /// reads through their seams — the on-screen flag and the
    /// shown-Desktop host (#1410) — never state, the away ledger,
    /// the census's per-window door or the topology directly.
    @Test("the gate reads the compositor in its one home")
    func gateReadsTheCompositor() throws {
        let file = Self.core.appendingPathComponent(
            "App/KiwiCore+DesktopRaiseGate.swift"
        )
        let source = SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        try #require(!source.isEmpty)
        #expect(source.contains("func raiseCrossesDesktops("))
        #expect(source.contains("windowIsOnScreen("))
        #expect(source.contains("windowIsOnShownDesktop("))
        for banned in [
            "awayWindows", "state.windows", "allSpaces(", "isCurrent",
            "readWindowSpace", "NativeSpaces.", "FloatDetection.",
        ] {
            #expect(!source.contains(banned), .init(rawValue: banned))
        }
    }

    /// The second raw read lives behind a seam's default alone, the
    /// shape the first one takes (#1410): the gate's own, and
    /// `readWasShown`'s over an earlier reading (#4233).
    @Test("the raw shown-Desktop read lives in the seams' defaults")
    func rawHostReadLivesInSeams() throws {
        let sites = try SourceScan.identifierSites(
            of: "NativeSpaces.isOnShownDesktop",
            under: Self.core
        )
        #expect(
            sites.map(\.file.lastPathComponent).sorted()
                == ["DesktopMemory.swift", "KiwiCore.swift"],
            .init(
                rawValue: "found "
                    + sites.map(\.site).joined(separator: ", ")
            )
        )
    }

    /// Every test core replaces this default, so no suite sees which
    /// Desktops it judges by: the reading it was handed.
    @Test("the earlier-reading default judges by the Desktops handed in")
    func wasShownReadsItsArgument() throws {
        let source = SourceScan.stripComments(
            try String(
                contentsOf: Self.core.appendingPathComponent(
                    "Profiles/DesktopMemory.swift"
                ),
                encoding: .utf8
            )
        )
        #expect(source.contains("isOnShownDesktop(window, in: { spaces })"))
    }

    /// Both reads default LIVE, so every suite built on
    /// `makeTestCore` would ask the host's WindowServer about a
    /// fixture id unless the factory pins them — in both twins.
    @Test("makeTestCore pins both raise-gate reads in both twins")
    func testCorePinsBothReads() throws {
        let tests = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Tests")
        let twins = ["KiwiDeskCoreTests", "KiwiDeskGuiTests"].map {
            tests.appendingPathComponent(
                "\($0)/TestCoreDesktopPins.swift"
            )
        }
        for twin in twins {
            let source = try SourceScan.strippedSource(at: twin)
            #expect(
                source.contains("windowIsOnScreen = { _ in nil }")
                    && source.contains(
                        "windowIsOnShownDesktop = { _ in nil }"
                    ),
                .init(rawValue: "\(twin.lastPathComponent) misses a pin")
            )
        }
    }
}

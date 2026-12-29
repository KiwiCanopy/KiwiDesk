import Foundation
import Testing

/// The per-Desktop census's seams (#1146): the private symbol is
/// spelled once, in the OS lane; a production reader reaches the
/// census through `DesktopMemory.readCensus`, the one door a
/// test pins too, never the builder; and the sweep that decides
/// removals never reads it — the on-screen census may REFUSE a
/// removal, never cause one (#1157), and the per-Desktop one is
/// downstream of that decision.
@Suite("The Desktop census stays behind its seams (#1146)", .tags(.census))
struct DesktopCensusSeamTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let sources = root.appendingPathComponent("Sources")
    private static let core = sources.appendingPathComponent("KiwiDeskCore")
    private static let tests = root.appendingPathComponent("Tests")
    /// Spelled in two halves so this file is not its own hit.
    private static let builder = "NativeSpaces." + "desktopCensus("

    @Test("the symbol is spelled once, in the OS lane")
    func symbolSpelledOnce() throws {
        let sites = try SourceScan.identifierSites(
            of: "\"SLSCopyWindowsWithOptionsAndTags\"",
            under: Self.sources
        )
        #expect(
            sites.count == 1
                && sites.first?.file.lastPathComponent
                    == "SkyLight+WindowCensus.swift",
            .init(
                rawValue: "found "
                    + sites.map(\.site).joined(separator: ", ")
            )
        )
    }

    /// The builder is called from the seam's default alone; a
    /// consumer calling it directly would be unpinnable from a
    /// test and would read the host's WindowServer under one.
    @Test("production reads the census through the seam")
    func productionReadsThroughTheSeam() throws {
        let direct = try SourceScan.identifierSites(
            of: Self.builder,
            under: Self.sources
        )
        #expect(
            direct.map(\.file.lastPathComponent) == ["DesktopMemory.swift"],
            .init(
                rawValue: "found "
                    + direct.map(\.site).joined(separator: ", ")
            )
        )
        let readers = try SourceScan.identifierSites(
            of: "desktopMemory.readCensus(",
            under: Self.core
        )
        let files = Set(readers.map(\.file.lastPathComponent))
        #expect(
            readers.count == 6
                && files == [
                    "KiwiCore+AwayWindows.swift",
                    // Another window of a moved app (#3943).
                    "KiwiCore+DesktopMoveRoute.swift",
                    "KiwiCore+LaunchReach.swift",
                    // The `self_test` probe (#1889): a nil reads
                    // as `failed`, never as a census.
                    "KiwiCore+SelfTest.swift",
                ],
            .init(
                rawValue: "expected the refresh, an away command's read, "
                    + "the boot seed, the app move, the reach and "
                    + "the self-test, found "
                    + readers.map(\.site).joined(separator: ", ")
            )
        )
    }

    /// The per-window door: the raw read lives behind the seam's
    /// default alone, and production asks the seam in exactly the
    /// places that classify or remember a window's Space, and in
    /// boot's judge of a restored hold (#1646).
    @Test("production reads a window's Space through the seam")
    func windowSpaceReadsThroughTheSeam() throws {
        // Unqualified: the one call sits inside the extension.
        let raw = try SourceScan.identifierSites(
            of: "nativeSpace(of:",
            under: Self.sources
        )
        #expect(
            raw.map(\.file.lastPathComponent) == ["NativeSpaces+Census.swift"],
            .init(rawValue: "found " + raw.map(\.site).joined(separator: ", "))
        )
        let readers = try SourceScan.identifierSites(
            of: "desktopMemory.readWindowSpace(",
            under: Self.core
        )
        let files = Set(readers.map(\.file.lastPathComponent))
        #expect(
            readers.count == 12
                && files == [
                    // An away window WindowServer reported
                    // destroyed (#2660) or KiwiHub closed (#3951),
                    // and a census miss on a full-screen Space
                    // (#2930).
                    "KiwiCore+AwayWindows.swift",
                    // The classifier, and the fullscreen arm's
                    // first beat (#2935).
                    "KiwiCore+GoneReason.swift",
                    "KiwiCore+DesktopFocusMemory.swift",
                    // A recorded window that closed (#3943).
                    "KiwiCore+DesktopMoveRoute.swift",
                    // Boot's judge of a restored hold (#1646).
                    "KiwiCore+HeldSpaceBoot.swift",
                    // The `self_test` probe of our own window
                    // (#1889).
                    "KiwiCore+SelfTest.swift",
                    // A window closed in the Dock (#4236).
                    "KiwiCore+SizesLeft.swift",
                    // A window staying on its Desktop: its number,
                    // and an app's closed one (#4233).
                    "KiwiCore+WindowAway.swift",
                ],
            .init(
                rawValue: "expected the classifier, the focus "
                    + "memory, the held judge, the away destroy "
                    + "check, the app move, the self-test, the closed "
                    + "minimized window, the window staying away and "
                    + "the hidden app's move, found "
                    + readers.map(\.site).joined(separator: ", ")
            )
        )
    }

    /// Every reach of the per-window symbol stays on its ruled sites,
    /// by call or by reference (#1410, #2968); the doors are
    /// os-private-apis-desktop-reads.md's.
    @Test("the raw per-window Space read has its ruled callers")
    func rawWindowSpaceReadHasRuledCallers() throws {
        let list = try SourceScan.identifierSites(
            of: "windowSpaces(",
            under: Self.sources
        )
        #expect(
            Set(list.map(\.file.lastPathComponent))
                == [
                    "SkyLight+WindowSpaces.swift",
                    "NativeSpaces+Census.swift",
                ]
                && list.count == 3,
            .init(
                rawValue: "found "
                    + list.map(\.site).joined(separator: ", ")
            )
        )
        let one = try SourceScan.identifierSites(
            of: "windowSpace(",
            under: Self.sources
        )
        #expect(
            Set(one.map(\.file.lastPathComponent))
                == ["SkyLight+WindowSpaces.swift", "NativeSpaces.swift"]
                && one.count == 2,
            .init(
                rawValue: "found "
                    + one.map(\.site).joined(separator: ", ")
            )
        )
        let census = "NativeSpaces+Census.swift"
        let memory = "DesktopMemory.swift"
        let doors: [(needle: String, files: Set<String>, count: Int)] = [
            ("windowSpaceReading", [census, memory], 2),
            ("isOnShownDesktop", [census, "KiwiCore.swift", memory], 6),
            ("anyOffShownDesktop", [census, memory], 2),
            (
                "desktopMemory.readWasShown",
                ["KiwiCore+JumpHiddenApp.swift"], 1
            ),
            (
                "desktopMemory.readOffShown",
                ["KiwiCore+HealStandDown.swift"], 1
            ),
            (
                "windowIsOnShownDesktop",
                [
                    "KiwiCore.swift", "KiwiCore+DesktopRaiseGate.swift",
                    "KiwiCore+WindowAway.swift",
                ], 3
            ),
            ("SkyLight.copySpacesForWindows", [census], 1),
            (
                "\"SLSCopySpacesForWindows\"",
                ["SkyLight+WindowSpaces.swift"], 1
            ),
        ]
        for door in doors {
            let sites = try SourceScan.identifierSites(
                of: door.needle,
                under: Self.sources
            )
            #expect(
                Set(sites.map(\.file.lastPathComponent)) == door.files
                    && sites.count == door.count,
                .init(
                    rawValue: "\(door.needle) found "
                        + sites.map(\.site).joined(separator: ", ")
                )
            )
        }
    }

    @Test("a test never calls the builder")
    func testsReachTheCensusThroughTheSeam() throws {
        let sites = try SourceScan.identifierSites(
            of: Self.builder,
            under: Self.tests
        )
        #expect(
            sites.isEmpty,
            .init(
                rawValue: "found "
                    + sites.map(\.site).joined(separator: ", ")
            )
        )
    }

    /// The one-way trust: no file of the event loop — the sweep,
    /// the heal, the carried gate, the boot passes — reads the
    /// per-Desktop census or the ledger. Every file under
    /// `Events/`, asserted non-empty so a moved directory cannot
    /// pass vacuously.
    @Test("the event loop never reads the per-Desktop census")
    func sweepStaysCensusBlind() throws {
        let events = Self.core.appendingPathComponent("Events")
        let files = try FileManager.default
            .contentsOfDirectory(atPath: events.path)
            .filter { $0.hasSuffix(".swift") }
        #expect(!files.isEmpty)
        for file in files {
            let source = try SourceScan.strippedSource(
                at: events.appendingPathComponent(file)
            )
            #expect(
                !source.contains("DesktopCensus")
                    && !source.contains("desktopCensus")
                    && !source.contains("awayWindows")
                    && !source.contains("readCensus")
                    && !source.contains("readWindowSpace")
                    && !source.contains("WindowSpaceReading")
                    && !source.contains("windowSpaceReading("),
                .init(rawValue: "Events/\(file) reads the per-Desktop census")
            )
        }
    }

    /// The owner list names a closed window for a while, so it says
    /// who owns a window, never that one exists (#4042).
    @Test("the owner list is read by boot's judge alone")
    func ownerListHasOneReader() throws {
        let readers = try SourceScan.identifierSites(
            of: "desktopMemory.readWindowOwners",
            under: Self.core
        )
        #expect(
            readers.map(\.file.lastPathComponent)
                == ["KiwiCore+HeldSpaceBoot.swift"]
        )
    }

    /// The map behind it is the host's own WindowServer.
    @Test("a new reader of the owner map is a ruling")
    func ownerMapReadersAreRuled() throws {
        let sites = try SourceScan.identifierSites(
            of: "allNormalWindowOwners",
            under: Self.core
        )
        #expect(
            Set(sites.map(\.file.lastPathComponent)) == [
                "AXHelper+WindowServer.swift", "JumpState.swift",
                "NativeSpaces+Census.swift", "DesktopMemory.swift",
            ]
        )
    }

    /// The compositor doors default LIVE, so every suite built
    /// on `makeTestCore` inherits the host's WindowServer unless
    /// the factory pins them — and a fixture id can be a real
    /// window there. Both twins carry every pin.
    @Test("makeTestCore pins every compositor door")
    func testCorePinsEveryDoor() throws {
        let twins = ["KiwiDeskCoreTests", "KiwiDeskGuiTests"].map {
            Self.tests.appendingPathComponent(
                "\($0)/TestCoreDesktopPins.swift"
            )
        }
        for twin in twins {
            let source = try SourceScan.strippedSource(at: twin)
            #expect(
                source.contains(
                    "desktopMemory.readWindowSpace = { _ in .unavailable }"
                )
                    && source.contains(
                        "desktopMemory.readCensus = { _ in nil }"
                    )
                    && source.contains(
                        "desktopMemory.readWindowOwners = { [:] }"
                    ),
                .init(rawValue: "\(twin.lastPathComponent) misses a pin")
            )
        }
    }
}

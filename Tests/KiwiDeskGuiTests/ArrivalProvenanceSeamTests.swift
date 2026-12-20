import Foundation
import Testing

/// The one "was this arrival created" door (#2630,
/// state-and-layout-launch-follow.md ▸ the #2478 bullet). Every test
/// core keeps `WindowCreateLedger` closed, so a reader of the ledger beside
/// the door, or an unwired consumer, leaves the behaviour suites
/// green: each needle is pinned by exact count and to its file.
@Suite("Arrival provenance has one door (#2630)", .tags(.census))
struct ArrivalProvenanceSeamTests {
    private static let core = SourceScan.repoRoot(
        from: #filePath
    ).appendingPathComponent("Sources/KiwiDeskCore")
    private static let door = "ArrivalProvenance.swift"
    private static let wiring = "KiwiCore+ArrivalProvenance.swift"

    /// needle → the one file that carries it, and how often.
    private static let wirings: [(String, String, Int)] = [
        // The ledger's one reader, inside the door.
        ("ledger.createdAt(", door, 1),
        ("ledger.createdBeforeBound(", door, 1),
        // The close-return mark, read before the fold and handed
        // in, never a closed set of the door's own (#2867).
        (
            "closeReturn: state.closedDepartures.contains(",
            wiring, 1
        ),
        // The door's one asker, then its consumers: the event
        // reason and the #2478 follow.
        ("arrivals.provenance(", wiring, 1),
        ("return arrivalProvenance(window)", wiring, 1),
        // Read ONCE per arrival, ahead of the fold, and handed to
        // each consumer, the plate fit's open (#3822) included.
        (
            "let provenance = arrivalProvenance(of: event)",
            "KiwiCore+Events.swift", 1
        ),
        ("provenance: provenance,", "KiwiCore+Events.swift", 3),
        // The value's consumers: the #2478 follow and the #2612
        // pocket claim.
        (
            "spawnVerdict(window, provenance: provenance)",
            "KiwiCore+LaunchFollow.swift", 1
        ),
        (
            "claimPocketArrival(event, provenance: provenance)",
            "KiwiCore+Events.swift", 1
        ),
        // The resolutions: a create, the bound, a destroy, a re-key.
        (
            "resolveArrivalCreated(id)",
            "KiwiCore+WindowServerWakeUp.swift", 1
        ),
        ("self?.resolveExpiredArrivals()", wiring, 1),
        ("flushHeldArrival(id)", "KiwiCore+Emitters.swift", 1),
        ("flushHeldArrival(old)", "KiwiCore+RekeyEvent.swift", 1),
        (
            "flushHeldArrivals(ofExitedApp: pid)",
            "KiwiCore+PreFold.swift", 1
        ),
        ("arrivals.reset()", "KiwiCore+Lifecycle.swift", 1),
        // The two adoption facts the event loop hands the door.
        (
            "arrivingFromAXCreate = true",
            "EventLoop+Notifications.swift", 1
        ),
        ("eventLoop.adoptsAsBootStep(pid:", wiring, 1),
    ]

    @Test("each wiring exists exactly as often as pinned, in its file")
    func wiringsArePinned() throws {
        for (needle, file, count) in Self.wirings {
            let sites = try SourceScan.identifierSites(
                of: needle,
                under: Self.core
            )
            #expect(
                sites.count == count
                    && sites.allSatisfy {
                        $0.file.lastPathComponent == file
                    },
                """
                expected \(count)× `\(needle)` in \(file), found: \
                \(sites.map(\.site).joined(separator: ", "))
                """
            )
        }
    }

    /// A second reader of "was it created" would be a second
    /// late-create resolution: the class, not one spelling.
    @Test("nothing outside the door reads the create ledger")
    func ledgerHasOneReader() throws {
        for read in ["createdAt(", "createdBeforeBound("] {
            let sites = try SourceScan.identifierSites(
                of: read,
                under: Self.core
            )
            #expect(
                Set(sites.map(\.file.lastPathComponent))
                    == [Self.door, "WindowCreateLedger.swift"],
                "\(read) found: \(sites.map(\.site))"
            )
        }
    }

    /// The close mark is the fold's, handed in (#2867): the door
    /// keeps no closed-id store of its own beside it. Reach: the
    /// door's own file and these two spellings; any other stored
    /// shape is `ArrivalKnownWindowTests` ▸ `doorStoresNoClosedSet`'s.
    @Test("the door keeps no closed set of its own")
    func noClosedSetInTheDoor() throws {
        for needle in ["closedDepartures", "Set<WindowID>"] {
            let sites = try SourceScan.identifierSites(
                of: needle,
                under: Self.core
            ).filter { $0.file.lastPathComponent == Self.door }
            #expect(sites.isEmpty, "found: \(sites.map(\.site))")
        }
    }

    /// The door is asked from the one site ahead of the fold: the
    /// two definitions and the forward between them, and `handle`.
    @Test("an arrival's provenance is read at one site")
    func readOnce() throws {
        let sites = try SourceScan.identifierSites(
            of: "arrivalProvenance(",
            under: Self.core
        )
        #expect(
            Set(sites.map(\.file.lastPathComponent))
                == [Self.wiring, "KiwiCore+Events.swift"]
                && sites.count == 4,
            "found: \(sites.map(\.site))"
        )
    }

    /// The event never decides its reason beside the door.
    @Test("the arrival's reason is classified in the door alone")
    func classifiedOnce() throws {
        let sites = try SourceScan.identifierSites(
            of: "WindowAppearReason.classify(",
            under: Self.core
        )
        #expect(
            sites.count == 1
                && sites.first?.file.lastPathComponent == Self.wiring,
            "found: \(sites.map(\.site))"
        )
    }
}

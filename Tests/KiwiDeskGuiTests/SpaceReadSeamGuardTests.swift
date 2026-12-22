import Foundation
import Testing

/// The display-UUID and active-Space reads stay behind their
/// `DesktopMemory` seams (#3442): live, each is a WindowServer
/// round trip on every bar refresh, ring sync and stand-down, and
/// the main-actor suites queued behind them. Both `makeTestCore`
/// twins pin them, so a Core site reading either directly runs
/// live in every fixture again.
///
/// Counted PER FILE, the `MouseButtonSeamGuardTests` shape: each
/// home holds exactly one read, so a second read grown inside it
/// reds as surely as a stray elsewhere. A needle matches the
/// QUALIFIED name with no identifier character after it, so a
/// point-free `.flatMap(NativeSpaces.displayUUID)` counts as a read
/// while `displayUUIDResolution` does not. Residue: `OS/`'s own reads
/// (`SpaceTopology` reaching the statics) and a read through another
/// API for the same fact are outside the scan; the stand-down's
/// verdict body is held by `ShownUserSpaceSeamTests`.
@Suite(
    "Display-UUID and active-Space reads stay behind their seams",
    .tags(.census)
)
struct SpaceReadSeamGuardTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let core = root.appendingPathComponent(
        "Sources/KiwiDeskCore"
    )

    /// Files under Core spelling `needle`, with their counts; with
    /// `whole`, only where no identifier character follows it.
    private func sites(
        of needle: String,
        whole: Bool = false
    ) throws -> [String: Int] {
        let pattern =
            NSRegularExpression.escapedPattern(for: needle)
            + (whole ? "(?![A-Za-z0-9_])" : "")
        let regex = try NSRegularExpression(pattern: pattern)
        var found: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: Self.core) {
            let text = try SourceScan.strippedSource(at: file)
            guard text.contains(needle) else { continue }
            let count = regex.numberOfMatches(
                in: text,
                range: NSRange(text.startIndex..., in: text)
            )
            if count > 0 { found[file.lastPathComponent] = count }
        }
        return found
    }

    @Test("the display-UUID read has its seam's default alone")
    func displayUUIDHasOneHome() throws {
        #expect(
            try sites(of: "NativeSpaces.displayUUID", whole: true)
                == ["DesktopMemory.swift": 1]
        )
    }

    @Test("the active-Space read has its seam's default alone")
    func activeSpaceIsUserHasOneHome() throws {
        #expect(
            try sites(of: "NativeSpaces.activeSpaceIsUser", whole: true)
                == ["DesktopMemory.swift": 1]
        )
        #expect(
            try sites(of: "desktopMemory.readActiveSpaceIsUser()")
                == [
                    "KiwiCore+AppBar.swift": 1,
                    "KiwiCore+DesktopSettle.swift": 1,
                ]
        )
    }

    /// The topology reads go through the core's own
    /// `DesktopMemory.topology` (#4171): a static read outside `OS/`,
    /// in Core or the GUI, reads the host past a test's pin, as does
    /// a fresh `SpaceTopology()` handed to a reader that takes one,
    /// or an extension of `NativeSpaces` reading it unqualified.
    @Test(
        "the topology reads stay behind the core's topology",
        arguments: [
            "NativeSpaces\\.allSpaces", "NativeSpaces\\.activeSpaceID",
            "NativeSpaces\\.currentSpace",
            "NativeSpaces\\.mainDisplayUUID",
            "NativeSpaces\\.desktopSnapshot",
            "NativeSpaces\\.activeDesktopNumber",
            "SpaceTopology(\\.init)?\\(", "extension NativeSpaces",
        ]
    )
    func topologyHasOneDoor(read: String) throws {
        let regex = try NSRegularExpression(
            pattern: read + "(?![A-Za-z0-9_])"
        )
        var strays: [String] = []
        for tree in ["Sources/KiwiDeskCore", "Sources/KiwiDesk"] {
            let base = Self.root.appendingPathComponent(tree)
            let files = try SourceScan.censusSources(under: base)
            #expect(files.count > 50, "\(tree) scanned nothing")
            for file in files {
                let path = file.path
                guard !path.contains("/Sources/KiwiDeskCore/OS/")
                else { continue }
                let text = try SourceScan.strippedSource(at: file)
                let hits = regex.numberOfMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text)
                )
                // The core's own topology is the one construction.
                let home =
                    read.hasPrefix("SpaceTopology")
                    && file.lastPathComponent == "DesktopMemory.swift"
                if hits > (home ? 1 : 0) {
                    strays.append(file.lastPathComponent)
                }
            }
        }
        #expect(strays.isEmpty, "static \(read) read in \(strays)")
    }

    /// Inside `OS/`, a direct topology read lives only where it is
    /// declared, in `SpaceTopology` and in a self-test row that
    /// checks that symbol: a helper deriving from the topology takes
    /// a `reading: SpaceTopology`, and any other row takes the fact
    /// through `PrivatePathContext` (#4171).
    @Test("OS/ reads the topology directly only at its homes")
    func osReadsHaveRuledHomes() throws {
        let topology = "SpaceTopology.swift"
        let skyLight = "SkyLight+SelfTest.swift"
        let bridge = "WMBridge+SelfTest.swift"
        let homes: [String: [String: Int]] = [
            "allSpaces": [
                "NativeSpaces.swift": 1, topology: 4, skyLight: 3,
                bridge: 1,
            ],
            "activeSpaceID": [
                "NativeSpaces.swift": 1, topology: 4, skyLight: 1,
            ],
            "currentSpace": [
                "NativeSpaces.swift": 3, topology: 2, skyLight: 1,
            ],
            "mainDisplayUUID": [
                "NativeSpaces+Desktop.swift": 1, topology: 3,
                "NativeSpaces+SelfTest.swift": 1, skyLight: 1,
            ],
        ]
        let os = Self.core.appendingPathComponent("OS")
        for (read, expected) in homes {
            // A call or a reference, bare or through the type.
            let regex = try NSRegularExpression(
                pattern: "(?<![A-Za-z0-9_.])"
                    + "(?:(?:NativeSpaces|Self|self)\\.)?"
                    + read + "(?![A-Za-z0-9_])"
            )
            var found: [String: Int] = [:]
            for file in try SourceScan.censusSources(under: os) {
                let text = try SourceScan.strippedSource(at: file)
                let count = regex.numberOfMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text)
                )
                if count > 0 { found[file.lastPathComponent] = count }
            }
            #expect(found == expected, "\(read) read at \(found)")
        }
    }

    /// The topology reads hold no stored static: a test pins
    /// its own core's `SpaceTopology`, never a process-wide
    /// value a concurrent suite reads (#4171). Matches a `static
    /// var` line with no getter brace, whatever its name.
    @Test("the topology reads keep no process-wide pin")
    func topologyKeepsNoGlobalPin() throws {
        let stored = try NSRegularExpression(
            pattern: #"\bstatic\b[^\n{]*\bvar\b[^\n{]*$"#,
            options: .anchorsMatchLines
        )
        let os = Self.core.appendingPathComponent("OS")
        var scanned = 0
        for file in try SourceScan.censusSources(under: os) {
            let name = file.lastPathComponent
            let home =
                name.hasPrefix("NativeSpaces")
                || name == "SpaceTopology.swift"
            guard home else { continue }
            scanned += 1
            let text = try SourceScan.strippedSource(at: file)
            let count = stored.numberOfMatches(
                in: text,
                range: NSRange(text.startIndex..., in: text)
            )
            #expect(count == 0, "\(name) stores \(count) static")
        }
        #expect(scanned >= 5, "scanned only \(scanned) files")
    }

    /// A deletion from BOTH twins is otherwise silent: the
    /// twins-identical scan sees only a one-sided one.
    @Test("makeTestCore pins both reads")
    func testCorePinsBothReads() throws {
        for twin in ["KiwiDeskCoreTests", "KiwiDeskGuiTests"] {
            let source = try SourceScan.strippedSource(
                at: Self.root.appendingPathComponent(
                    "Tests/\(twin)/TestCoreDesktopPins.swift"
                )
            )
            #expect(
                source.contains(
                    "core.desktopMemory.readDisplayUUID = { display in"
                ),
                "\(twin) misses the display-UUID pin"
            )
            #expect(
                source.contains(
                    "if let known = testDisplayUUIDs[display]"
                ),
                "\(twin) reads the display UUID live"
            )
            // Whitespace-free, so a reflow keeps the pin readable.
            let squeezed = source.filter { !$0.isWhitespace }
            #expect(
                squeezed.contains(
                    "core.desktopMemory.readActiveSpaceIsUser={true}"
                ),
                "\(twin) misses the active-Space pin"
            )
        }
    }
}

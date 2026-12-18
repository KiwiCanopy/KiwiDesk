import Foundation
import Testing

/// The local gate filters to the suites a diff names, plus every
/// `.census` suite (#4013, the `verify-gate` skill). A suite that
/// reads a source tree reds on files no filter names, so it
/// carries the tag; one that does not would only slow the gate.
/// The door decides which is which, per suite file and the files
/// that extend its type (`X+Y.swift`, `extension XTests {`).
@Suite("Whole-tree suites carry the census tag", .tags(.census))
struct CensusTagTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// The doors: one per target, the trees lister, and the
    /// `SourceScan` helpers that walk a tree themselves.
    private static let doors = [
        "SourceScan.censusSources(", "SourceScan.targetTrees(",
        "CensusScan.sources(", "SourceScan.interpolatingFrames(",
        "SourceScan.logSeamDeclarations(", "SourceScan.identifierSites(",
        "ChromeScanRoots.sources(",
    ]

    /// Where a door or the tag is declared rather than called.
    private static let homes: Set<String> = [
        "SourceScan+Census.swift", "SourceScan+Sources.swift",
        "SourceScan+InterpolatedLabels.swift",
        "SourceScan+LogSeams.swift", "SourceScan+MachineTouch.swift",
        "SourceScan+ChromeRoots.swift",
        "CensusScan.swift",
    ]

    /// The suite a file belongs to: the `…Tests` type it extends
    /// at top level, else its name before `+`.
    private static func suite(of file: URL, source: String) -> String {
        let name = file.deletingPathExtension().lastPathComponent
        let owner = source.firstMatch(
            of: /(?:^|\n)extension (\w+Tests) \{/
        )
        return owner.map { String($0.1) }
            ?? String(name.prefix { $0 != "+" })
    }

    @Test("a suite calls a tree door exactly when it is tagged")
    func doorAndTagAgree() throws {
        let files = try SourceScan.censusSources(
            under: Self.root.appendingPathComponent("Tests")
        )
        .filter { !Self.homes.contains($0.lastPathComponent) }
        var scans: Set<String> = []
        var tags: Set<String> = []
        for file in files {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let suite = Self.suite(of: file, source: source)
            if Self.doors.contains(where: source.contains) {
                scans.insert(suite)
            }
            if source.contains(".tags(.census)") { tags.insert(suite) }
        }
        #expect(
            scans.subtracting(tags).isEmpty,
            "tree scan, no .census: \(scans.subtracting(tags))"
        )
        #expect(
            tags.subtracting(scans).isEmpty,
            ".census, no tree scan: \(tags.subtracting(scans))"
        )
        // An empty walk passes both checks having read nothing.
        #expect(tags.count > 100, "\(tags.count) census suites")
    }
}

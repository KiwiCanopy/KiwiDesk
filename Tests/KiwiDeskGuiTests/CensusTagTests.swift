import Foundation
import Testing

/// The local gate filters to the suites a diff names, plus every
/// `.census` suite (#4013, the `verify-gate` skill). A suite that
/// reads a source tree reds on files no filter names, so it carries
/// the tag; one that does not would only slow the gate. A door call
/// belongs to the top-level declaration it sits in, or before any,
/// to the file's name up to `+`. A helper type that calls a door is
/// its own group with no tag, so a new wrapper reds until it is
/// homed and named a door. Nested suites are not told apart from
/// their parent, and a declaration whose modifiers the pattern
/// below lacks folds into the one before it.
@Suite("Tree-scanning suites carry the census tag", .tags(.census))
struct CensusTagTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// The doors: one per target, the trees lister, and the helpers
    /// in `homes` that walk a tree themselves.
    private static let doors = [
        "SourceScan.censusSources(", "SourceScan.censusPaths(",
        "SourceScan.targetTrees(",
        "CensusScan.sources(", "SourceScan.interpolatingFrames(",
        "SourceScan.logSeamDeclarations(", "SourceScan.identifierSites(",
        "ChromeScanRoots.sources(", "SettingsThemeSource.text(",
        "SettingsThemeSource.files(",
    ]

    /// Where a door or the tag is declared rather than called.
    private static let homes: Set<String> = [
        "SourceScan+Census.swift", "SourceScan+Sources.swift",
        "SourceScan+InterpolatedLabels.swift",
        "SourceScan+LogSeams.swift", "SourceScan+MachineTouch.swift",
        "SourceScan+ChromeRoots.swift", "SettingsThemeSource.swift",
        "CensusScan.swift",
    ]

    /// Files that walk a directory by hand, each with what it walks.
    /// A source tree goes through a door instead; the one walk that
    /// reads more than source is also in `sourceWalkers`.
    private static let walkers: [String: String] = [
        "ClipboardFixture.swift": "a test history's own folder",
        "MigrationBackupTests.swift": "a fixture's backup folder",
        "LicensePackagingTests.swift": "fetched packages in .build",
        "TestDeskFixtureTests.swift": "the test desk's fixture files",
        "InstructionPinTests.swift": "the whole checkout, Sources too",
        "AXDumpCorpusTests.swift": "the AX dump corpus",
        "RuleFileShapeTests.swift": "the rule files under .claude",
        "ResourceBundleNameTests.swift": "the bundles in .build",
        "SourceScanSourcesTests.swift": "the primitive it tests",
    ]

    /// Hand walkers that read `Sources` or `Tests` among the rest, so
    /// their suite carries the tag as a door call would ask.
    private static let sourceWalkers: Set = ["InstructionPinTests"]

    /// A top-level declaration, after any attributes on its line.
    private static var declaration: Regex<(Substring, Substring)> {
        #/
        ^ (?: @\w+ (?: \( .* \) )? \s+ )*
        (?: (?: private | fileprivate | internal | public | final
            | nonisolated | indirect ) \s+ )*
        (?: struct | enum | class | actor | extension ) \s+ (\w+)
        /#
    }

    @Test("a suite calls a tree door exactly when it is tagged")
    func doorAndTagAgree() throws {
        let files = try SourceScan.censusSources(
            under: Self.root.appendingPathComponent("Tests")
        )
        .filter { !Self.homes.contains($0.lastPathComponent) }
        let declaration = Self.declaration
        var scans = Self.sourceWalkers
        var tags: Set<String> = []
        for file in files {
            let base = String(
                file.deletingPathExtension().lastPathComponent
                    .prefix { $0 != "+" }
            )
            var owner = base
            var tagPending = false
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            for line in source.split(separator: "\n") {
                let tagged = line.contains(".tags(.census)")
                if let decl = line.firstMatch(of: declaration) {
                    owner = String(decl.1)
                    if tagPending || tagged { tags.insert(owner) }
                    tagPending = false
                    continue
                }
                if tagged { tagPending = true }
                if Self.doors.contains(where: line.contains) {
                    scans.insert(owner)
                }
            }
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

    /// A walk built by hand escapes the door and so the tag, which
    /// is the #4013 red; a bare `swiftSources` call does too. A
    /// one-level `contentsOfDirectory` listing is not held here.
    @Test("no file walks a directory outside the doors")
    func noBareWalker() throws {
        var found: Set<String> = []
        for file in try SourceScan.censusSources(
            under: Self.root.appendingPathComponent("Tests")
        ) where !Self.homes.contains(file.lastPathComponent) {
            let source = try SourceScan.strippedSource(at: file)
            let walks = [
                ".enumerator(", "swiftSources(", "subpathsOfDirectory(",
                "subpaths(atPath",
            ]
            if walks.contains(where: source.contains) {
                found.insert(file.lastPathComponent)
            }
        }
        found.remove("CensusTagTests.swift")
        #expect(found == Set(Self.walkers.keys))
        #expect(
            Self.sourceWalkers.isSubset(
                of: Self.walkers.keys.map { String($0.dropLast(6)) }
            )
        )
    }
}

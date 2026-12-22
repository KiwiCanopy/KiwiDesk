import Foundation
import Testing

/// A test's topology never reads the host's WindowServer (#4216):
/// every live read in `SpaceTopology` stands behind `readsHost`,
/// which `pinnedOnly` turns off, and a test builds no other kind.
/// `ShownUserSpaceSeamTests` holds both `makeTestCore` twins to it.
/// `SpaceReadSeamGuardTests` holds the production doors. Residue: a
/// topology a test reaches through a helper in Core, and a bare
/// `DesktopMemory()`, whose topology is live.
@Suite("A test's topology answers its pins alone", .tags(.census))
struct TestTopologyHostGuardTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    private func count(_ pattern: String, in text: String) throws -> Int {
        try NSRegularExpression(pattern: pattern).numberOfMatches(
            in: text,
            range: NSRange(text.startIndex..., in: text)
        )
    }

    @Test("every live topology read asks readsHost first")
    func liveReadsAreGated() throws {
        let source = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/OS/SpaceTopology.swift"
            )
        ).filter { !$0.isWhitespace }
        // `number(of:in:)` is pure over its arguments.
        let live = try count("NativeSpaces\\.(?!number\\()", in: source)
        let gated = try count(
            "guardreadsHostelse\\{return(?:nil|\\[\\])\\}#endif"
                + "returnNativeSpaces\\.(?!number\\()",
            in: source
        )
        #expect(live >= 4, "found only \(live) live reads")
        #expect(gated == live, "\(live - gated) reads skip readsHost")
    }

    @Test("a test builds its topology as pinnedOnly")
    func testsBuildPinnedOnly() throws {
        let tests = Self.root.appendingPathComponent("Tests")
        for tree in SourceScan.targetTrees(under: tests) {
            let files = try SourceScan.censusSources(under: tree)
            #expect(files.count > 100, "\(tree.path) scanned nothing")
            for file in files {
                let text = try SourceScan.blankedSource(at: file)
                let bare = try count(Self.bareTopology, in: text)
                #expect(bare == 0, "\(file.lastPathComponent)")
            }
        }
    }

    /// A construction, spelled out or implicit, or a
    /// `topology` replaced by anything but `pinnedOnly`.
    private static let bareTopology =
        #"SpaceTopology\s*(?:\.\s*init\s*)?\("#
        + #"|:\s*SpaceTopology\s*=\s*\.\s*init\b"#
        + #"|\breading:\s*\.\s*init\s*\(\s*\)"#
        + #"|\.\s*topology\s*=(?!=)\s*"#
        + #"(?!(?:SpaceTopology)?\s*\.\s*pinnedOnly\b)\S"#

    /// The scan's own shapes, both ways.
    @Test(
        "the construction scan reads its shapes",
        arguments: [
            ("var one = SpaceTopology()", 1),
            ("let one = SpaceTopology.init()", 1),
            ("core.desktopMemory.topology = .init()", 1),
            ("core.desktopMemory.topology = other", 1),
            ("store.topology = .init()", 1),
            ("var one: SpaceTopology = .init()", 1),
            ("NativeSpaces.activeSpaceIsUser(reading: .init())", 1),
            ("scope(reading: .init(name: one))", 0),
            ("core.desktopMemory.topology = .pinnedOnly", 0),
            ("memory.topology = SpaceTopology.pinnedOnly", 0),
            ("var one: SpaceTopology = .pinnedOnly", 0),
            ("var one = SpaceTopology.pinnedOnly", 0),
            ("core.desktopMemory.topology.pinnedSpaces = []", 0),
            ("func read(_ topology: SpaceTopology) {}", 0),
        ]
    )
    func constructionShapes(source: String, expected: Int) throws {
        #expect(
            try count(Self.bareTopology, in: source) == expected,
            "\(source)"
        )
    }
}

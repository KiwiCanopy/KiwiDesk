import Foundation
import Testing

/// `ChromeScanRoots` is the one list of trees the chrome guards
/// scan (#828), so its read is proven once here rather than by a
/// copy in each guard: a root that yields nothing retires every
/// one of them over that tree in silence (#635).
@Suite("Chrome scan roots", .tags(.census))
struct ChromeScanRootsTests {
    @Test("every scan root is actually read")
    func everyScanRootIsRead() throws {
        for root in ChromeScanRoots.urls(from: #filePath) {
            #expect(
                !(try SourceScan.censusSources(under: root))
                    .isEmpty,
                Comment(
                    rawValue: "\(root.lastPathComponent) yielded "
                        + "no Swift files — the chrome guards no "
                        + "longer cover that tree"
                )
            )
        }
        // Derived from what the scan READ, never from the
        // literal list: deleting a root leaves the loop above
        // green, having faithfully checked whatever remains.
        #expect(
            try ChromeScanRoots.sources(from: #filePath).contains {
                $0.path.contains("/Onboarding/")
            }
        )
    }

    /// The gui siblings whose guards scan every chrome tree: a root
    /// none of their `paths:` names is scanned there, but their
    /// rules never load for an edit in it (#3983).
    private static let siblingsOverEveryRoot = [
        "gui-conventions.md", "gui-shell.md", "gui-layout.md",
        "gui-colour.md", "gui-strips.md", "gui-pictures.md",
        "gui-presentations.md",
    ]

    @Test("every root loads the siblings its guards bind")
    func siblingsLoadInEveryRoot() throws {
        let rules = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(".claude/rules")
        for name in Self.siblingsOverEveryRoot {
            let text = try String(
                contentsOf: rules.appendingPathComponent(name),
                encoding: .utf8
            )
            let front = text.components(separatedBy: "\n---")[0]
            let entries = Set(
                front.components(separatedBy: "\n").map {
                    $0.trimmingCharacters(in: .whitespaces)
                }
            )
            try #require(entries.contains("paths:"), "\(name)")
            for root in ChromeScanRoots.paths {
                #expect(
                    entries.contains("- \"\(root)/**\""),
                    "\(name) never loads in \(root)"
                )
            }
        }
    }
}

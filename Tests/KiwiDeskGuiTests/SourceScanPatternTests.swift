import Foundation
import Testing

/// A scan pattern written wrong fails its own test and no other
/// (#4550).
@Suite("Source scan patterns (#4550)")
struct SourceScanPatternTests {
    private let source = "let a = 1"

    /// Runs `scan`, which has to record one issue naming `pattern`.
    private func refuses(
        _ pattern: String,
        _ scan: (String) -> Bool
    ) {
        withKnownIssue {
            #expect(scan(pattern), "a refused pattern finds nothing")
        } matching: { issue in
            issue.comments.contains { $0.rawValue.contains(pattern) }
        }
    }

    @Test("a pattern that captures nothing is an issue, not a crash")
    func noCapture() {
        refuses("let") {
            SourceScan.allMatches(in: source, pattern: $0).isEmpty
        }
        refuses("let") {
            SourceScan.firstMatch(in: source, pattern: $0) == nil
        }
        refuses("(let)") {
            SourceScan.allMatchGroups(in: source, pattern: $0, groups: [1, 2])
                .isEmpty
        }
    }

    @Test("a pattern that does not compile is an issue, not no match")
    func invalid() {
        refuses("(let") {
            SourceScan.allMatches(in: source, pattern: $0).isEmpty
        }
        refuses("(let") {
            SourceScan.firstMatch(in: source, pattern: $0) == nil
        }
        refuses("(let") {
            SourceScan.allMatchGroups(in: source, pattern: $0, groups: [1])
                .isEmpty
        }
    }

    @Test("a good pattern answers as before")
    func good() {
        #expect(
            SourceScan.allMatches(in: source, pattern: "let (a)") == ["a"]
        )
        #expect(SourceScan.firstMatch(in: source, pattern: "(b)") == nil)
        #expect(
            SourceScan.allMatchGroups(
                in: source,
                pattern: "(let) (b)?",
                groups: [1, 2]
            ) == [[1: "let"]]
        )
    }
}

import Foundation
import Testing

/// `scripts/census-filter` (#4013): the `--filter` pattern the local
/// gate adds for the `.census` suites, since the toolchain takes no
/// tag filter. Its names are held to the suites the source tags, so
/// a tagged suite the script misreads is not left out of the gate.
@Suite("Census filter script (#4013)", .tags(.census))
struct CensusFilterScriptTests {
    var repoRoot: URL { scriptFixtureRepoRoot() }

    /// The type each `@Suite` carrying `.census` declares: the first
    /// declaration after the tag. The script reads only a top-level
    /// `struct`, so any other shape is recorded as an issue.
    private func taggedSuites() throws -> Set<String> {
        var names: Set<String> = []
        let declaration = #/(struct|class|enum|actor|extension)\s+(\w+)/#
        for (path, url) in try CensusScan.sources(under: "Tests") {
            let text = try String(contentsOf: url, encoding: .utf8)
            var rest = Substring(text)
            while let tag = rest.range(of: "@Suite") {
                let atLineStart =
                    tag.lowerBound == text.startIndex
                    || text[text.index(before: tag.lowerBound)] == "\n"
                rest = rest[tag.upperBound...]
                guard
                    let decl = rest.firstMatch(of: declaration),
                    rest[..<decl.range.lowerBound]
                        .contains(".tags(.census)")
                else { continue }
                #expect(
                    decl.1 == "struct" && atLineStart,
                    "\(path): a .census suite is a top-level struct"
                )
                names.insert(String(decl.2))
            }
        }
        return names
    }

    @Test("the pattern names every tagged suite, and only those")
    func patternNamesTheTaggedSuites() throws {
        let run = try spawn(
            "/bin/bash",
            ["scripts/census-filter"],
            currentDirectory: repoRoot
        )
        try #require(run.status == 0, "\(run.stderr)")
        let pattern = run.stdout.trimmingCharacters(in: .newlines)
        try #require(pattern.hasPrefix("\\.(") && pattern.hasSuffix(")/"))
        let body = pattern.dropFirst(3).dropLast(2)
        let tagged = try taggedSuites()
        #expect(Set(body.split(separator: "|").map(String.init)) == tagged)
        #expect(tagged.count > 100, "\(tagged.count) tagged suites")
        let regex = try Regex(pattern)
        #expect(
            "KiwiDeskCoreTests.CensusFilterScriptTests/x()".contains(regex)
        )
        #expect(!"KiwiDeskCoreTests.ExecTests/x()".contains(regex))
    }

    @Test("the script refuses a tree with too few tagged suites")
    func refusesAThinTree() throws {
        let run = try spawn(
            "/bin/bash",
            ["scripts/census-filter", testTemporaryDirectory.path],
            currentDirectory: repoRoot
        )
        #expect(run.status != 0)
        #expect(run.stdout.isEmpty, "\(run.stdout)")
    }
}

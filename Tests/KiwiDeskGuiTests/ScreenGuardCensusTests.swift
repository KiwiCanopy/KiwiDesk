import Foundation
import Testing

/// A test that needs a screen says so with
/// `.enabled(if: NSScreen.main != nil)`, so a host without one
/// reports it SKIPPED (#4035). A `guard` or `if` that ends the test
/// in a bare `return` when no screen answers makes it PASS having
/// checked nothing; what it reads is `try #require`d instead.
///
/// Caught: a check on `NSScreen` or `ScreenList` itself, and a
/// `guard` on a helper whose own check answers nil or false.
/// Helpers are known by name across both trees, so a namesake's
/// caller `#require`s too. Unseen: a helper two calls away, one
/// answering nil with no check of its own, and an `if` caller.
/// Matched on each file of both test trees with comments and
/// literals blanked and all whitespace removed, so a condition
/// swift format splits is still one needle. Needles are spelled in
/// pieces so this file never matches its own scan.
@Suite("Screen-bound tests skip, never pass empty", .tags(.census))
struct ScreenGuardCensusTests {
    private static let testTrees = SourceScan.targetTrees(
        under: SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Tests")
    )

    private static let screen = "(?:NS" + "Screen|Screen" + "List)"

    /// A condition up to its own `{`, stepping over a closure
    /// argument (`core({ $0 })`), so a needle never spans two
    /// statements.
    private static let condition = "(?:[^{}]|[(,:]\\{[^{}]*\\})*?"

    /// A check on a screen read that returns bare.
    static let direct =
        "(?:guard\(condition)\(screen)\(condition)else"
        + "|if\(condition)\(screen)\(condition))\\{return\\}"

    /// A function whose own check answers nil or false.
    static let helperCheck =
        "(?:guard|if)[^{]*\(screen)[^{]*\\{return(?:nil|false)\\}"

    /// A caller of one of `names` that returns bare on its answer.
    static func callerShape(_ names: Set<String>) -> String {
        let alternatives = names.sorted().joined(separator: "|")
        // Whitespace is gone: `try self.rig(` reads `tryself.rig(`.
        return "guard(?:\(condition)[^A-Za-z0-9_.])?(?:try|await)*"
            + "(?:self\\.)?(?:\(alternatives))"
            + "(?=\\()\(condition)else\\{return\\}"
    }

    /// The empty passes in `sources`, each collapsed: direct checks,
    /// and callers of a helper any of them declares.
    static func scan(_ sources: [String]) throws -> (
        direct: [String], chained: [String]
    ) {
        let direct = try Regex(Self.direct)
        let check = try Regex(Self.helperCheck)
        var helpers: Set<String> = []
        for source in sources {
            for (name, body) in functions(in: source)
            where body.contains(check) {
                helpers.insert(name)
            }
        }
        var hits: (direct: [String], chained: [String]) = ([], [])
        let caller = try Regex(callerShape(helpers))
        for source in sources {
            // Most files read no screen; skip the slow regex there.
            if source.contains("Screen") {
                for match in source.matches(of: direct) {
                    hits.direct.append(
                        String(source[match.range].prefix(60))
                    )
                }
            }
            guard helpers.contains(where: { source.contains($0 + "(") })
            else { continue }
            for match in source.matches(of: caller) {
                hits.chained.append(String(source[match.range].prefix(60)))
            }
        }
        return hits
    }

    /// `func name` and its balanced body, over collapsed source.
    static func functions(
        in source: String
    ) -> [(String, Substring)] {
        var out: [(String, Substring)] = []
        for match in source.matches(of: /func(\w+)[(<]/) {
            guard
                let open = source[match.range.upperBound...]
                    .firstIndex(of: "{")
            else { continue }
            var depth = 0
            var end = open
            for index in source[open...].indices {
                if source[index] == "{" { depth += 1 }
                if source[index] == "}" { depth -= 1 }
                if depth == 0 {
                    end = index
                    break
                }
            }
            out.append((String(match.output.1), source[open...end]))
        }
        return out
    }

    private static func collapse(_ source: String) -> String {
        source.filter { !$0.isWhitespace }
    }

    private static let spellings: [String] = [
        "guard NS" + "Screen.main != nil else { return }",
        "guard let s = NS" + "Screen.main,\n let d = s.id\n else {"
            + " return }",
        "guard !NS" + "Screen.screens.isEmpty else { return }",
        "let a = b\nif NS" + "Screen.main == nil { return }",
        "if a { } else if NS" + "Screen.main == nil { return }",
        "guard let m = Screen" + "List.all.first?.id else { return }",
    ]

    private static let callers: [String] = [
        "guard let (c, d) = twoScreens(\"x\") else { return }",
        "guard pan(core) else { return }",
        "guard x, let c = try twoScreens(\"y\") else { return }",
        "guard let c = twoScreens({ $0 }) else { return }",
        "guard let r = try self.twoScreens() else { return }",
    ]

    private static let requiredAnswers: [String] = [
        "guard let s = NS" + "Screen.main else { return nil }",
        "let c = try #require(twoScreens(\"x\"))",
        "guard let c = otwoScreens(\"x\") else { return }",
        "guard let c = retrytwoScreens(\"x\") else { return }",
    ]

    @Test("no screen check ends a test in a bare return")
    func noEmptyPass() throws {
        var scanned: [Int] = []
        var sources: [String] = []
        for tree in Self.testTrees {
            let files = try SourceScan.censusSources(under: tree)
            scanned.append(files.count)
            for file in files {
                let blanked = try SourceScan.blankedSource(at: file)
                sources.append(Self.collapse(blanked))
            }
        }
        // A gutted walk would pass the clauses below.
        #expect(scanned.count == 2)
        #expect(scanned.allSatisfy { $0 > 100 }, "\(scanned)")
        let hits = try Self.scan(sources)
        #expect(hits.direct.isEmpty, "\(hits.direct.sorted())")
        #expect(hits.chained.isEmpty, "\(hits.chained.sorted())")
    }

    /// Each shape over the spellings it exists for, so a narrowed
    /// pattern reds here even while the tree is clean.
    @Test(
        "each spelling of the empty pass is caught",
        arguments: Self.spellings
    )
    func spellingIsCaught(spelling: String) throws {
        let hits = try Self.scan([Self.collapse(spelling)])
        #expect(hits.direct.count == 1)
    }

    /// The helper and its caller apart, as the fixtures split them.
    @Test(
        "a caller returning bare on a screen helper is caught",
        arguments: Self.callers
    )
    func chainIsCaught(caller: String) throws {
        let helpers = [
            "func twoScreens(_ m: String) -> (Int, Int)? {\n"
                + " guard let s = Screen" + "List.all.first\n"
                + " else { return nil }\n return (1, 2) }",
            "private func pan(_ c: Int) -> Bool {\n guard let s = NS"
                + "Screen.main else { return false }\n return true }",
        ].map(Self.collapse)
        let hits = try Self.scan(helpers + [Self.collapse(caller)])
        #expect(hits.chained.count == 1, "\(hits)")
        #expect(hits.direct.isEmpty)
    }

    @Test(
        "an answer the test requires is no empty pass",
        arguments: Self.requiredAnswers
    )
    func requiredAnswerIsLeft(source: String) throws {
        let helper = Self.collapse(
            "func twoScreens(_ m: String) -> Int? {\n guard NS"
                + "Screen.main != nil else { return nil }\n return 1 }"
        )
        let hits = try Self.scan([helper, Self.collapse(source)])
        #expect(hits.direct.isEmpty, "\(hits)")
        #expect(hits.chained.isEmpty, "\(hits)")
    }
}

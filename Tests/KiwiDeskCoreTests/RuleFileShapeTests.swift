import Foundation
import Testing

/// The shape of `.claude/rules/` (#3983): a rule file loads whole
/// on every edit its `paths:` match, so it stays under a ceiling,
/// and it sits flat, where the other instruction suites list it.
@Suite("Rule file shape (#3983)")
struct RuleFileShapeTests {
    /// Lines a rule file may have, frontmatter included.
    private static let ceiling = 400

    /// The files not split yet — the one copy. A split removes its
    /// entry, and nothing joins: a file that outgrows the ceiling is
    /// split instead.
    private static let notSplitYet: Set<String> = [
        "accessibility.md", "bars.md", "borders.md",
        "config-vocabulary.md", "gui.md", "input-and-animation.md",
        "localization.md", "os-private-apis.md",
        "packaging-and-release.md", "profiles.md", "site.md",
        "tests.md",
    ]

    /// The files that open with a contents list (#4021); a split
    /// retires the entry with its `notSplitYet` one.
    private static let owesContents: Set<String> = [
        "bars.md", "gui.md", "profiles.md",
    ]

    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // KiwiDeskCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // repo root
    }

    /// Every `.md` at any depth under `.claude/rules`, as its path
    /// relative to that folder and its text.
    private func ruleFiles() throws -> [String: String] {
        let root =
            repoRoot
            .appendingPathComponent(".claude")
            .appendingPathComponent("rules")
        var out: [String: String] = [:]
        for path in try FileManager.default
            .subpathsOfDirectory(atPath: root.path)
        where path.hasSuffix(".md") {
            out[path] = try String(
                contentsOf: root.appendingPathComponent(path),
                encoding: .utf8
            )
        }
        try #require(out.count >= 15, "only found \(out.count) files")
        return out
    }

    @Test("A rule file stays under the ceiling, or is listed")
    func ceilingHolds() throws {
        let lengths = try ruleFiles().mapValues {
            $0.components(separatedBy: "\n").count
                - ($0.hasSuffix("\n") ? 1 : 0)
        }
        let over = Set(lengths.filter { $0.value > Self.ceiling }.keys)
        let grown = over.subtracting(Self.notSplitYet).sorted()
        let done = Self.notSplitYet.subtracting(over).sorted()
        #expect(
            grown.isEmpty,
            "over \(Self.ceiling) lines, split by topic: \(grown)"
        )
        #expect(
            done.isEmpty,
            "under the ceiling or gone, drop the entry: \(done)"
        )
    }

    @Test("No rule file sits in a subfolder")
    func filesAreFlat() throws {
        let nested = try ruleFiles().keys
            .filter { $0.contains("/") }.sorted()
        #expect(
            nested.isEmpty,
            """
            RuleCitationTests, InstructionPinTests and \
            CiPathFilterTests list the folder flat and never read: \
            \(nested)
            """
        )
    }

    @Test("A contents list is the file's own headings, in order")
    func contentsMatchHeadings() throws {
        let files = try ruleFiles()
        for file in Self.owesContents.intersection(Self.notSplitYet) {
            let text = try #require(files[file], "\(file) is gone")
            #expect(
                Self.contents(text) != nil,
                "\(file): its contents list no longer parses"
            )
        }
        for (file, text) in files {
            guard let listed = Self.contents(text) else { continue }
            let headings = Self.headings(text)
            #expect(
                listed == headings,
                """
                \(file): listed only \
                \(listed.filter { !headings.contains($0) }), heading \
                only \(headings.filter { !listed.contains($0) }); \
                both empty means an order or a repeat differs
                """
            )
        }
    }

    @Test("The contents and heading parsers read what they claim")
    func parsersRead() {
        let text = """
            # Title

            Contents — one line per `##` section:

            - One
            - Two, which
              wraps

            ## One

            ```
            ## fenced
            ```

            - a bullet, not an entry

            ## Two, which wraps
            """
        #expect(Self.contents(text) == ["One", "Two, which wraps"])
        #expect(Self.headings(text) == ["One", "Two, which wraps"])
        #expect(Self.contents("# Title\n\n## One\n") == nil)
    }

    /// A rule file no index names is found only by the paths it
    /// already matches, never by a reader of AGENTS.md; a row whose
    /// file is gone sends that reader nowhere.
    @Test("AGENTS.md and the family indexes link exactly the files")
    func indexesMatchFiles() throws {
        let files = try ruleFiles()
        let hub = try String(
            contentsOf: repoRoot.appendingPathComponent("AGENTS.md"),
            encoding: .utf8
        )
        let prefix = ".claude/rules/"
        var linked = Set(
            Self.rowTargets(hub).filter { $0.hasPrefix(prefix) }
                .map { String($0.dropFirst(prefix.count)) }
        )
        for (index, text) in files {
            let family = index.dropLast(3) + "-"
            linked.formUnion(
                Self.rowTargets(text).filter { $0.hasPrefix(family) }
            )
        }
        let unlinked = Set(files.keys).subtracting(linked).sorted()
        let dead = linked.subtracting(files.keys).sorted()
        #expect(unlinked.isEmpty, "in no index: \(unlinked)")
        #expect(dead.isEmpty, "index rows with no file: \(dead)")
    }

    /// The link target in the first cell of each table row.
    private static func rowTargets(_ text: String) -> [String] {
        text.matches(of: #/(?m)^\| \[[^\]]+\]\(([^)]+)\) \|/#)
            .map { String($0.1) }
    }

    /// The entries under the `Contents —` line, a wrapped one joined,
    /// or nil for a file without the list.
    private static func contents(_ text: String) -> [String]? {
        let lines = text.components(separatedBy: "\n")
        guard
            let start = lines.firstIndex(where: {
                $0.hasPrefix("Contents —")
            })
        else { return nil }
        var out: [String] = []
        for line in lines[(start + 1)...] {
            if line.hasPrefix("## ") { break }
            if line.hasPrefix("- ") {
                out.append(String(line.dropFirst(2)))
            } else if line.hasPrefix("  "), let last = out.popLast() {
                out.append(
                    last + " " + line.trimmingCharacters(in: .whitespaces)
                )
            }
        }
        return out
    }

    /// The `##` headings, skipping fenced code.
    private static func headings(_ text: String) -> [String] {
        var fenced = false
        return text.components(separatedBy: "\n").compactMap { line in
            if line.hasPrefix("```") { fenced.toggle() }
            guard !fenced, line.hasPrefix("## ") else { return nil }
            return String(line.dropFirst(3))
        }
    }
}

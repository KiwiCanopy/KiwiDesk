import Foundation
import Testing

/// **CI skips the macOS jobs on a release sweep, and on nothing
/// else like it** (#4105). Each test runs `scripts/ci-release-only`
/// against a throwaway repository whose base carries the real sweep
/// and a small docs tree, so the verdict is the script's own. A
/// wrong yes lands an untested docs change. `CiStampOnlyTests` holds
/// the stamp half and the wiring in `ci.yml`.
@Suite("CI skips a release sweep (#4105)")
struct CiReleaseSweepTests {
    private static let branch = "chore/changelog-v9.0.0"
    private static let marked =
        "# Guide\n\n:::unreleased\nA new thing.\n:::\n\nOld.\n"
    private static let swept = "# Guide\n\nA new thing.\n\nOld.\n"
    /// Built in the scratch tree only: CI skips a `site/**` change,
    /// so this suite may not read the real one
    /// (`CiPathFilterTests` ▸ `allowed`).
    private static let site = "site"
    private static let feed = "\(site)/public/appcast.xml"
    private static let plugin = "\(site)/remark-unreleased.mjs"
    private static let directive =
        "export const DIRECTIVE = \"unreleased\";\n"

    /// A repository at the sweep's base, its branch checked out.
    private struct Desk {
        let repo: URL

        init(branch: String) throws {
            repo =
                testTemporaryDirectory
                .appendingPathComponent("ci-sweep-\(UUID().uuidString)")
            try FileManager.default.createDirectory(
                at: repo,
                withIntermediateDirectories: true
            )
            try git(["init", "-q", "-b", "main"])
            for path in [
                "scripts/unreleased-strip", ".github/ci-ignore.txt",
            ] {
                let real = scriptFixtureRepoRoot()
                    .appendingPathComponent(path)
                try write(
                    String(contentsOf: real, encoding: .utf8),
                    to: path
                )
            }
            try write(directive, to: plugin)
            try write("<rss/>\n", to: feed)
            try write(marked, to: "docs/guide.md")
            try write(marked, to: "docs/deep/cli.md")
            try write(swept, to: "docs/plain.md")
            try write("x\n", to: "docs/data.json")
            try write("let a = 1\n", to: "Sources/A.swift")
            try commit("base")
            try git(["checkout", "-q", "-b", branch])
        }

        func remove() {
            try? FileManager.default.removeItem(at: repo)
        }

        func git(_ arguments: [String]) throws {
            let run = try spawn(
                "/usr/bin/git",
                [
                    "-c", "user.name=t", "-c", "user.email=t@t", "-c",
                    "commit.gpgsign=false",
                ] + arguments,
                currentDirectory: repo
            )
            try #require(
                run.status == 0,
                "git \(arguments): \(run.stderr)"
            )
        }

        func write(_ text: String, to path: String) throws {
            let url = repo.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try text.write(to: url, atomically: true, encoding: .utf8)
        }

        func commit(_ message: String) throws {
            try git(["add", "-A"])
            try git(["commit", "-q", "-m", message])
        }

        /// Run as ci.yml runs it: the script's text, never its path.
        func verdict(_ branch: String) throws -> ScriptRun {
            let script = try String(
                contentsOf: scriptFixtureRepoRoot()
                    .appendingPathComponent("scripts/ci-release-only"),
                encoding: .utf8
            )
            return try spawn(
                "/bin/bash",
                ["-c", script, "ci-release-only", branch, "main"],
                currentDirectory: repo
            )
        }
    }

    /// The script's answer for a sweep plus `edit`.
    private func verdict(
        branch: String = Self.branch,
        _ edit: (Desk) throws -> Void = { _ in }
    ) throws -> ScriptRun {
        let desk = try Desk(branch: branch)
        defer { desk.remove() }
        try desk.write("<rss>new</rss>\n", to: Self.feed)
        try desk.write(Self.swept, to: "docs/guide.md")
        try desk.write(Self.swept, to: "docs/deep/cli.md")
        try edit(desk)
        try desk.commit("head")
        return try desk.verdict(branch)
    }

    /// Refused, and for the reason the case is about.
    private func expectNo(
        _ run: ScriptRun,
        _ reason: String,
        _ location: SourceLocation = #_sourceLocation
    ) {
        #expect(run.status == 1, sourceLocation: location)
        #expect(
            run.stdout.contains(reason),
            "\(run.stdout)\(run.stderr)",
            sourceLocation: location
        )
    }

    @Test("a sweep skips CI")
    func sweepSkips() throws {
        let run = try verdict()
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        #expect(run.stdout.contains("release sweep only"))
    }

    /// A marker that was wrong to retire goes back without a run.
    @Test("a marker put back skips CI")
    func markerPutBackSkips() throws {
        let run = try verdict {
            try $0.write(Self.marked, to: "docs/plain.md")
        }
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
    }

    @Test("the same sweep on another branch runs CI")
    func otherBranchRuns() throws {
        expectNo(
            try verdict(branch: "docs/changelog"),
            "not a release branch"
        )
    }

    /// The sweep's page, changed by more than its fences. The sweep
    /// drops an opener whole, so text beside one is invisible to it.
    @Test(
        "a page edit beside the markers runs CI",
        arguments: [
            swept + "More.\n",
            swept.replacing("Old", with: "New"),
            String(swept.dropLast()),
            marked.replacing("unreleased", with: "typo"),
            marked.replacing("thing.\n", with: "thing.\r\n"),
            marked.replacing(":::\n", with: ":::\r\n"),
            marked.replacing("unreleased", with: "unreleased[New]"),
            marked.replacing("unreleased", with: "unreleased New"),
            marked.replacing("unreleased", with: "unreleased\0New"),
        ]
    )
    func pageEditRuns(_ text: String) throws {
        expectNo(
            try verdict { try $0.write(text, to: "docs/guide.md") },
            "more than fences: docs/guide.md"
        )
    }

    /// Text already beside an opener goes with the marker's line.
    @Test("retiring a marker that carries text runs CI")
    func labelledMarkerRuns() throws {
        let desk = try Desk(branch: "other")
        defer { desk.remove() }
        try desk.git(["checkout", "-q", "main"])
        try desk.write(
            Self.marked.replacing("unreleased", with: "unreleased[Real]"),
            to: "docs/guide.md"
        )
        try desk.commit("labelled")
        try desk.git(["checkout", "-q", "-b", Self.branch])
        try desk.write(Self.swept, to: "docs/guide.md")
        try desk.commit("head")
        expectNo(try desk.verdict(Self.branch), "more than fences")
    }

    /// Bare fences alone, yet not the marker's: one left unclosed,
    /// and one that stays on the page.
    @Test("a fence the sweep would not retire runs CI")
    func otherFenceRuns() throws {
        expectNo(
            try verdict {
                try $0.write(
                    Self.marked.replacing("\n:::\n", with: "\n"),
                    to: "docs/guide.md"
                )
            },
            "pages after the change"
        )
        expectNo(
            try verdict {
                try $0.write(Self.swept + ":::\n", to: "docs/guide.md")
            },
            "more than the unreleased markers"
        )
    }

    /// Both sides of the comparison must be read: a page whose own
    /// base is malformed proves nothing about the change.
    @Test("a base page the sweep cannot read runs CI")
    func malformedBaseRuns() throws {
        let desk = try Desk(branch: "other")
        defer { desk.remove() }
        try desk.git(["checkout", "-q", "main"])
        try desk.write(
            Self.marked.replacing("\n:::\n", with: "\n"),
            to: "docs/guide.md"
        )
        try desk.commit("malformed")
        try desk.git(["checkout", "-q", "-b", Self.branch])
        try desk.write(Self.swept, to: "docs/guide.md")
        try desk.commit("head")
        expectNo(
            try desk.verdict(Self.branch),
            "pages before the change"
        )
    }

    @Test("a page added, deleted, moved or made executable runs CI")
    func pageSetChangeRuns() throws {
        let reason = "more than an edit in place"
        expectNo(
            try verdict { try $0.write(Self.swept, to: "docs/new.md") },
            reason
        )
        expectNo(
            try verdict { try $0.git(["rm", "-q", "docs/plain.md"]) },
            reason
        )
        expectNo(
            try verdict {
                try $0.git(["mv", "docs/plain.md", "docs/moved.md"])
            },
            reason
        )
        expectNo(
            try verdict {
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: $0.repo.appendingPathComponent(
                        "docs/guide.md"
                    ).path
                )
            },
            reason
        )
    }

    @Test(
        "any other file beside the sweep runs CI",
        arguments: [
            "Sources/A.swift", "docs/data.json", "docsy/a.md",
            "sitemap.txt", "scripts/unreleased-strip",
        ]
    )
    func otherFileRuns(_ path: String) throws {
        expectNo(
            try verdict { try $0.write("changed\n", to: path) },
            "more than the sweep's files: \(path)"
        )
    }

    /// The list, the sweep and the marker's spelling come from the
    /// base: the head's copies here would each turn the no to a yes.
    @Test("the head's own list and parser are never read")
    func judgedByTheBase() throws {
        expectNo(
            try verdict {
                try $0.write("Sources/**\n.github/**\n", to: ignoreList)
                try $0.write("let a = 2\n", to: "Sources/A.swift")
            },
            "more than the sweep's files"
        )
        // On the ignore list, so the rename of the marker is no
        // refusal of its own; read from the head it would make the
        // base's `:::unreleased` pages malformed instead.
        let run = try verdict {
            try $0.write(
                "export const DIRECTIVE = \"other\";\n",
                to: Self.plugin
            )
        }
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
    }

    private let ignoreList = ".github/ci-ignore.txt"

    /// A renamed branch there would quietly bring the full run back.
    @Test("changelog.yml names the branch the sweep clause reads")
    func branchIsTheWorkflows() throws {
        let yaml = try workflowSource("changelog.yml")
        #expect(yaml.contains(#"BRANCH="chore/changelog-${LABEL}""#))
    }
}

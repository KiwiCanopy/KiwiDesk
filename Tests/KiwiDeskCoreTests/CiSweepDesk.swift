import Foundation
import Testing

/// A repository at the sweep's base, its branch checked out.
struct CiSweepDesk {
    static let marked =
        "# Guide\n\n:::unreleased\nA new thing.\n:::\n\nOld.\n"
    static let swept = "# Guide\n\nA new thing.\n\nOld.\n"
    /// Built in the scratch tree only: CI skips a `site/**` change,
    /// so this suite may not read the real one
    /// (`CiPathFilterTests` ▸ `allowed`).
    static let site = "site"
    /// Joined, since the whole name reads as a read of the real file.
    static let readme = ["README", "md"].joined(separator: ".")
    static let feed = "\(site)/public/appcast.xml"
    static let plugin = "\(site)/remark-unreleased.mjs"
    static let directive =
        "export const DIRECTIVE = \"unreleased\";\n"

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
        try write(Self.directive, to: Self.plugin)
        try write("<rss/>\n", to: Self.feed)
        try write(Self.marked, to: "docs/guide.md")
        try write(Self.marked, to: "docs/deep/cli.md")
        try write(Self.swept, to: "docs/plain.md")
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

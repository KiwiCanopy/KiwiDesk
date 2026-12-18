import Foundation
import Testing

/// `scripts/install-hooks.sh` installs the shared `pre-commit` link
/// from the main checkout and from any of its worktrees, where
/// `.git` is a file (#4034). Each case runs the real script, copied
/// into a fixture repository of its own, never the developer's
/// clone. Named into the `ExecTests` partition: it holds real child
/// processes.
@Suite("install-hooks.sh installs from a checkout or a worktree")
struct ExecTestsInstallHooks {
    @Test("a worktree installs into the shared hooks folder")
    func worktreeInstalls() throws {
        let fixture = try HooksFixture()
        defer { fixture.remove() }
        let run = try fixture.install(from: fixture.worktree)
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        #expect(
            try fixture.hookTarget() == fixture.mainPreCommit,
            "the link must point into the main checkout"
        )
    }

    @Test("the main checkout installs into its hooks folder")
    func mainCheckoutInstalls() throws {
        let fixture = try HooksFixture()
        defer { fixture.remove() }
        let run = try fixture.install(from: fixture.repo)
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        #expect(try fixture.hookTarget() == fixture.mainPreCommit)
    }
}

/// A repository holding a copy of `install-hooks.sh` and stub
/// scripts it marks executable, with one worktree `wt`.
private struct HooksFixture {
    let root: URL
    var repo: URL { root.appendingPathComponent("repo") }
    var worktree: URL { root.appendingPathComponent("wt") }
    var mainPreCommit: String {
        repo.appendingPathComponent("scripts/pre-commit").path
    }

    init() throws {
        root =
            testTemporaryDirectory
            .appendingPathComponent("hooks-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        let scripts = repo.appendingPathComponent("scripts")
        let files = FileManager.default
        try files.createDirectory(
            at: scripts,
            withIntermediateDirectories: true
        )
        try files.copyItem(
            at: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/install-hooks.sh"),
            to: scripts.appendingPathComponent("install-hooks.sh")
        )
        for name in ["pre-commit", "lint.sh", "check-doc-anchors"] {
            try "#!/bin/sh\n".write(
                to: scripts.appendingPathComponent(name),
                atomically: true,
                encoding: .utf8
            )
        }
        try git(["init", "-q"])
        try git(["add", "-A"])
        try git([
            "-c", "user.name=t", "-c", "user.email=t@t",
            "commit", "-q", "-m", "x",
        ])
        try git(["worktree", "add", "-q", "--detach", "../wt"])
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    func install(from checkout: URL) throws -> ScriptRun {
        try spawn(
            "/bin/bash",
            [
                checkout.appendingPathComponent(
                    "scripts/install-hooks.sh"
                ).path
            ],
            currentDirectory: checkout
        )
    }

    /// Where the shared `pre-commit` link points, in the same
    /// spelling as `root`: git writes `/private/var/…`, and
    /// Foundation's resolution drops the `/private`.
    func hookTarget() throws -> String {
        let target = try FileManager.default.destinationOfSymbolicLink(
            atPath: repo.appendingPathComponent(".git/hooks/pre-commit")
                .path
        )
        return URL(fileURLWithPath: target).resolvingSymlinksInPath()
            .path
    }

    private func git(_ arguments: [String]) throws {
        let run = try spawn(
            "/usr/bin/git",
            arguments,
            currentDirectory: repo
        )
        #expect(run.status == 0, "git \(arguments): \(run.stderr)")
    }
}

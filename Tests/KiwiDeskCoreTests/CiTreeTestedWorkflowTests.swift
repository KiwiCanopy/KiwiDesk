import Foundation
import Testing

/// `ci.yml`'s half of the tree skip (#4012): when it asks, what it
/// asks, and the marks it leaves for `scripts/ci-passed`. The steps
/// run here as shell, on `ReleaseCutDesk`'s repository.
@Suite("ci.yml asks for the tree skip and names every skip")
struct CiTreeTestedWorkflowTests {
    private typealias Desk = ReleaseCutDesk
    private static let ask = "Ask whether a pull request passed this tree"
    private static let compare = "Compare the tested tree with the head's"

    /// The step's trimmed lines, its `if:` folded onto one.
    private func lines(_ step: String) throws -> [String] {
        let text = try workflowStep(step, in: workflowSource("ci.yml"))
        return text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// Runs the step's `run: |` body, answering what it writes to
    /// GITHUB_OUTPUT.
    private func output(
        of step: String,
        on desk: Desk,
        _ extra: [String: String] = [:]
    ) throws -> String {
        let all = try lines(step)
        let start = try #require(all.firstIndex(of: "run: |"))
        let body = all[(start + 1)...].filter { !$0.hasPrefix("#") }
            .joined(separator: "\n")
        let out = desk.root.appendingPathComponent(
            "output-\(UUID().uuidString)"
        )
        try Data().write(to: out)
        var env = desk.environment.merging(extra) { $1 }
        env["GITHUB_OUTPUT"] = out.path
        let run = try spawn(
            "/bin/bash",
            ["-c", body],
            environment: env,
            currentDirectory: desk.repo
        )
        #expect(run.status == 0, "\(run.stderr)")
        return try String(contentsOf: out, encoding: .utf8)
    }

    /// Both ways: a renamed mark would switch the skip off without a
    /// word, or refuse every cut.
    @Test("each mark is gated on its own answer and read by name")
    func marksMatch() throws {
        let gates = [
            Desk.headsOwn: "steps.tree.outputs.own == 'true'",
            Desk.ignored: "steps.filter.outputs.ignored == 'true'",
            Desk.passedBefore: "steps.tested.outputs.passed == 'true'",
        ]
        let script = try String(
            contentsOf: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/ci-passed"),
            encoding: .utf8
        )
        let changes = try #require(
            CiPathFilterTests.jobBlock(
                "changes",
                in: try workflowSource("ci.yml")
            )
        )
        #expect(!changes.contains("continue-on-error:"))
        for (mark, gate) in gates {
            #expect(try lines(mark).contains("if: \(gate)"), "\(mark)")
            #expect(changes.contains("- name: \(mark)\n"), "\(mark)")
            #expect(script.contains(" = \"\(mark)\"\n"), "\(mark)")
        }
        let named = script.components(separatedBy: "\"Skipped, ").count - 1
        let written =
            changes.components(separatedBy: "- name: Skipped, ").count - 1
        #expect(named == 2)
        #expect(written == named)
    }

    /// A dispatch is the remedy `ci-passed` prints, so it never
    /// skips; another branch's push is nobody's merged tree.
    @Test("only a push to main that owes the suite is asked about")
    func onlyMainAsks() throws {
        let step = try lines(Self.ask).joined(separator: " ")
        #expect(
            step.contains(
                "if: >- github.event_name == 'push' "
                    + "&& github.ref == 'refs/heads/main' "
                    + "&& steps.filter.outputs.run == 'true' timeout"
            ),
            "\(step)"
        )
        let changes = try #require(
            CiPathFilterTests.jobBlock(
                "changes",
                in: try workflowSource("ci.yml")
            )
        ).split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
        #expect(
            changes.contains(
                "run: >- ${{ steps.tested.outputs.passed == 'true' "
                    + "&& 'false' || steps.filter.outputs.run }}"
            )
        )
        // The release build takes the filter's own answer, so main
        // builds a tree its pull request passed (#4493).
        #expect(
            changes.contains("release: ${{ steps.filter.outputs.run }}")
        )
        #expect(step.contains("BEFORE: ${{ github.event.before }}"))
        // Without its reads `ci-passed` is refused and says no every
        // time, so the skip would stop without a red.
        #expect(
            changes.contains(
                "permissions: contents: read actions: read "
                    + "pull-requests: read outputs:"
            )
        )
        #expect(step.contains("GH_TOKEN: ${{ github.token }}"))
        // What the gates above read their answers off.
        #expect(try lines(Self.ask).contains("id: tested"))
        #expect(try lines(Self.compare).contains("id: tree"))
    }

    /// In a shared group GitHub cancels the waiting run when a third
    /// arrives, so a merge could lose its release build (#4493).
    @Test("no push waits behind, or is cancelled by, another")
    func everyPushHasItsOwnGroup() throws {
        let yaml = try workflowSource("ci.yml")
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
        let wanted = """
            concurrency: group: >- ci-${{ github.event_name == 'push' \
            && github.sha || github.ref }} cancel-in-progress: >- \
            ${{ github.event_name != 'push' \
            && github.ref != 'refs/heads/main' \
            && !startsWith(github.ref, 'refs/heads/release/') }} jobs:
            """
        #expect(yaml.contains(wanted))
    }

    /// The judge is the commit before the push: the pushed one's own
    /// copy says yes to everything here, and so does its `json.py`,
    /// which Python would import from the checkout without `-I`.
    @Test("the answer comes from the commit before the push")
    func judgedByTheCommitBefore() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let before = try desk.git(["rev-parse", "HEAD"])
        let script = desk.repo.appendingPathComponent("scripts/ci-passed")
        try Data("pass\n".utf8).write(to: script)
        try Data("raise SystemExit(0)\n".utf8)
            .write(to: desk.repo.appendingPathComponent("json.py"))
        let sha = try desk.land("change")
        let head = try desk.git(
            ["commit-tree", "HEAD^{tree}", "-p", "HEAD^", "-m", "head"]
        )
        let env = ["BEFORE": before]
        #expect(try output(of: Self.ask, on: desk, env) == "")
        try desk.answer(sha, pulls: [.init(head: head)])
        let run = Desk.Run(
            event: "pull_request",
            jobs: Desk.jobs(suite: "success", release: "skipped"),
            marks: [Desk.headsOwn]
        )
        try desk.answer(head, [run])
        #expect(try output(of: Self.ask, on: desk, env) == "passed=true\n")
        // No script there yet, or no such commit: everything runs.
        let gone = ["BEFORE": String(repeating: "0", count: 40)]
        #expect(try output(of: Self.ask, on: desk, gone) == "")
        try desk.takeGitHubDown()
        #expect(try output(of: Self.ask, on: desk, env) == "")
    }

    /// GitHub's pull request checkout: the base first, the head
    /// second.
    @Test("a head behind its base is not marked as tested")
    func behindHeadIsUnmarked() throws {
        let desk = try Desk()
        defer { desk.remove() }
        try desk.git(["checkout", "-q", "-b", "fix/x"])
        let head = try desk.land("change")
        try desk.git(["checkout", "-q", "main"])
        func merge() throws -> String {
            try desk.git(["checkout", "-q", "--detach", "main"])
            try desk.git(["merge", "-q", "--no-ff", "-m", "merge", head])
            return try output(of: Self.compare, on: desk)
        }
        #expect(try merge() == "own=true\n")
        try desk.git(["checkout", "-q", "main"])
        try desk.land("main-moved")
        #expect(try merge() == "")
        #expect(
            try lines(Self.compare)
                .contains("if: github.event_name == 'pull_request'")
        )
    }
}

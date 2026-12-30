import Foundation
import Testing

/// `scripts/ci-passed` says whether CI ran the whole suite green
/// for a commit (#4101), over a fake `gh` on `ReleaseCutDesk`. A
/// wrong yes cuts a release on an untested tree, so every answer but
/// a proven pass is a refusal (1), and only GitHub not answering is
/// the caller's cue to run the suite itself (3).
@Suite("ci-passed reads the suite jobs, not the run's colour")
struct CiPassedTests {
    private typealias Desk = ReleaseCutDesk

    @Test("a green suite passes")
    func greenPasses() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let sha = try desk.git(["rev-parse", "HEAD"])
        try desk.answer(sha, [.init(jobs: Desk.jobs(suite: "success"))])
        let run = try desk.ciPassed()
        #expect(run.status == 0, "\(run.stderr)")
    }

    /// The run and its required check are green here too (1d5eb9712).
    @Test(
        "a skipped commit takes its parent's answer",
        arguments: [("success", Int32(0)), ("failure", 1)]
    )
    func skipStepsToTheParent(
        _ parent: String,
        _ status: Int32
    ) throws {
        let desk = try Desk()
        defer { desk.remove() }
        let tested = try desk.git(["rev-parse", "HEAD"])
        let first = try desk.land("image-1")
        let second = try desk.land("image-2")
        try desk.answer(tested, [.init(jobs: Desk.jobs(suite: parent))])
        for sha in [first, second] {
            let skipped = Desk.Run(
                jobs: Desk.jobs(suite: "skipped"),
                marks: [Desk.ignored]
            )
            try desk.answer(sha, [skipped])
        }
        let run = try desk.ciPassed()
        #expect(run.status == status, "\(run.stdout)\(run.stderr)")
        let told = run.stdout + run.stderr
        #expect(told.contains(tested.prefix(9)), "\(told)")
    }

    /// Each with a tested parent, so a wrong step back would pass.
    @Test(
        "anything short of a pass refuses",
        arguments: [
            "failure", "cancelled", "timed_out", "unfinished", "one-skipped",
            "one-missing", "filter-failed", "dispatch-skipped", "no-run",
            "pull-request-only", "other-branch-only", "unnamed-skip",
            "marked-elsewhere", "release-skipped", "release-missing",
            "release-failed", "ignored-release-failed",
        ]
    )
    func shortOfAPassRefuses(_ shape: String) throws {
        let desk = try Desk()
        defer { desk.remove() }
        let parent = try desk.git(["rev-parse", "HEAD"])
        let green = Desk.Run(jobs: Desk.jobs(suite: "success"))
        try desk.answer(parent, [green])
        let sha = try desk.land("change")
        var run = green
        var remedy = "gh workflow run ci.yml --ref main"
        switch shape {
        case "unfinished":
            run.status = "in_progress"
            run.jobs["Test Core"] = .some(nil)
            remedy = "gh run watch "
        case "one-skipped":
            run.jobs["Test Core"] = "skipped"
            run.marks = [Desk.ignored]
        case "one-missing": run.jobs["Test Core"] = nil
        case "release-skipped":
            run.jobs[Desk.releaseJob] = "skipped"
            run.marks = [Desk.ignored]
        case "release-missing": run.jobs[Desk.releaseJob] = nil
        case "release-failed":
            run.jobs[Desk.releaseJob] = "failure"
            remedy = "gh run rerun "
        case "ignored-release-failed":
            run.jobs = Desk.jobs(suite: "skipped", release: "failure")
            run.marks = [Desk.ignored]
        case "filter-failed":
            run.jobs = Desk.jobs(suite: "skipped", filter: "failure")
            run.marks = [Desk.ignored]
        case "dispatch-skipped":
            run.jobs = Desk.jobs(suite: "skipped")
            run.event = "workflow_dispatch"
            run.marks = [Desk.ignored]
        case "unnamed-skip": run.jobs = Desk.jobs(suite: "skipped")
        case "marked-elsewhere":
            run.jobs = Desk.jobs(suite: "skipped")
            run.marks = [Desk.ignored]
            run.markedJob = "Test Core"
        case "no-run": break
        case "pull-request-only": run.event = "pull_request"
        case "other-branch-only": run.branch = "fix/x"
        default:
            run.jobs["Test Core"] = .some(shape)
            remedy = "gh run rerun "
        }
        if shape != "no-run" { try desk.answer(sha, [run]) }
        let result = try desk.ciPassed()
        #expect(result.status == 1, "\(result.stdout)\(result.stderr)")
        #expect(result.stderr.contains(remedy), "\(result.stderr)")
    }

    /// Listed in both orders, so a place in the list never decides.
    @Test(
        "the newest run decides",
        arguments: [
            ("success", "failure", Int32(0)), ("failure", "success", 1),
        ]
    )
    func newestRunDecides(
        _ newest: String,
        _ older: String,
        _ status: Int32
    ) throws {
        let desk = try Desk()
        defer { desk.remove() }
        let sha = try desk.git(["rev-parse", "HEAD"])
        func run(_ number: Int, _ suite: String) -> Desk.Run {
            .init(
                event: "workflow_dispatch",
                number: number,
                jobs: Desk.jobs(suite: suite)
            )
        }
        for order in [[2, 1], [1, 2]] {
            try desk.answer(
                sha,
                order.map { run($0, $0 == 2 ? newest : older) }
            )
            let result = try desk.ciPassed()
            #expect(result.status == status, "\(order) \(result.stderr)")
        }
    }

    @Test("GitHub not answering is no verdict")
    func downIsNoVerdict() throws {
        let desk = try Desk()
        defer { desk.remove() }
        try desk.takeGitHubDown()
        #expect(try desk.ciPassed().status == 3)
    }

    /// A list cut off by a failed page is not the list.
    @Test("an answer gh broke off is no verdict")
    func tornAnswerIsNoVerdict() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let sha = try desk.git(["rev-parse", "HEAD"])
        try desk.answer(sha, [.init(jobs: Desk.jobs(suite: "success"))])
        try desk.tearAnswers()
        #expect(try desk.ciPassed().status == 3)
    }

    /// No `gh` at all, and an answer that is not the API's.
    @Test("a missing gh and an unreadable answer are no verdict")
    func unusableGhIsNoVerdict() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let sha = try desk.git(["rev-parse", "HEAD"])
        for answer in ["<html>", #"[{"message": "x"}]"#] {
            try Data(answer.utf8).write(
                to: desk.answers.appendingPathComponent("runs-\(sha)")
            )
            #expect(try desk.ciPassed().status == 3, "\(answer)")
        }
        var env = desk.environment
        env["PATH"] = "/usr/bin:/bin"
        let bare = try spawn(
            "/usr/bin/python3",
            [desk.repo.appendingPathComponent("scripts/ci-passed").path]
                + ["HEAD"],
            environment: env,
            currentDirectory: desk.repo
        )
        #expect(bare.status == 3, "\(bare.stderr)")
    }

    /// Both ways: a renamed job would refuse every cut, and a new
    /// gated job the script does not know would go unread.
    @Test("the required jobs are the ones ci.yml gates")
    func requiredJobsAreCis() throws {
        let yaml = try workflowSource("ci.yml")
        func name(_ id: String) throws -> String {
            let block = try #require(
                CiPathFilterTests.jobBlock(id, in: yaml)
            )
            let line = try #require(
                block.split(separator: "\n")
                    .first { $0.hasPrefix("    name: ") }
            )
            return String(line.dropFirst("    name: ".count))
                .trimmingCharacters(in: .whitespaces)
        }
        func gated(_ answer: String) throws -> [String] {
            try CiPathFilterTests.jobIDs(in: yaml).filter {
                (CiPathFilterTests.jobGate($0, in: yaml) ?? "")
                    .contains("needs.changes.outputs.\(answer) == 'true'")
            }.map(name)
        }
        let suite = try gated("run")
        #expect(suite.count >= 2)
        #expect(try gated("release") == [Desk.releaseJob])
        let script = try String(
            contentsOf: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/ci-passed"),
            encoding: .utf8
        )
        let list = try #require(
            script.components(separatedBy: "\nSUITE = [").dropFirst()
                .first?.components(separatedBy: "]").first
        )
        let required = list.components(separatedBy: "\"").enumerated()
            .filter { $0.offset % 2 == 1 }.map(\.element)
        #expect(required.sorted() == suite.sorted())
        #expect(script.contains("\nRELEASE = \"\(Desk.releaseJob)\"\n"))
        #expect(required.sorted() == Desk.suiteJobs.sorted())
        let filter = try name("changes")
        #expect(script.contains("\nFILTER = \"\(filter)\"\n"))
        #expect(filter == Desk.filterJob)
    }
}

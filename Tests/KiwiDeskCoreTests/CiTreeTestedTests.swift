import Foundation
import Testing

/// `scripts/ci-passed` on a commit its pull request already passed
/// (#4012), over `ReleaseCutDesk`'s fake `gh`. A wrong yes leaves a
/// tree on main that no CI ever ran, so each case that says no
/// differs from the one that says yes by one fact.
@Suite("main trusts a pull request only for the tree it passed")
struct CiTreeTestedTests {
    private typealias Desk = ReleaseCutDesk
    private static let ask = "--by-pull-request"

    /// A squash merge on main: its commit, and the head it came from.
    private struct Landed {
        let desk: Desk
        let sha: String
        let head: String
        var run = Desk.Run(
            event: "pull_request",
            branch: "fix/x",
            jobs: Desk.jobs(suite: "success", release: "skipped"),
            marks: [Desk.headsOwn]
        )

        init() throws {
            desk = try Desk()
            sha = try desk.land("change")
            head = try desk.git(
                ["commit-tree", "HEAD^{tree}", "-p", "HEAD^", "-m", "head"]
            )
        }

        /// What the pull request answers for its own commit.
        func asked() throws -> ScriptRun {
            try desk.answer(head, [run])
            return try desk.ciPassed(CiTreeTestedTests.ask, "HEAD")
        }
    }

    private func expectNo(
        _ run: ScriptRun,
        _ reason: String,
        _ location: SourceLocation = #_sourceLocation
    ) {
        #expect(run.status == 1, sourceLocation: location)
        #expect(
            run.stderr.contains(reason),
            "\(run.stdout)\(run.stderr)",
            sourceLocation: location
        )
    }

    @Test("a green pull request with the same tree is a yes")
    func sameTreePasses() throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        let run = try landed.asked()
        #expect(run.status == 0, "\(run.stderr)")
    }

    @Test("a pull request linked late is still found")
    func lateLinkIsFound() throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)],
            late: true
        )
        let run = try landed.asked()
        #expect(run.status == 0, "\(run.stderr)")
    }

    /// What a stamp, a release sweep, an instruction-only and an
    /// ignored-path pull request leave: green, with jobs skipped.
    @Test(
        "a pull request that ran less than the suite is a no",
        arguments: [
            "Build, Lint & Test GUI", "Test Core", "all",
        ],
        [
            "skipped", "failure", "cancelled", "timed_out", "unfinished",
            "missing",
        ]
    )
    func partialRunIsNo(_ job: String, _ result: String) throws {
        var landed = try Landed()
        defer { landed.desk.remove() }
        for name in job == "all" ? Desk.suiteJobs : [job] {
            if result == "missing" {
                landed.run.jobs.removeValue(forKey: name)
            } else {
                landed.run.jobs[name] =
                    .some(result == "unfinished" ? nil : result)
            }
        }
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        expectNo(try landed.asked(), "did not pass the whole suite")
    }

    /// The run merged the head into a base holding something else:
    /// another branch before a retarget, or a main that moved on.
    @Test("a run on another tree than the head's is a no")
    func otherTestedTreeIsNo() throws {
        var landed = try Landed()
        defer { landed.desk.remove() }
        landed.run.marks = []
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        expectNo(try landed.asked(), "was tested on another tree")
    }

    @Test("a head with another tree is a no")
    func otherHeadTreeIsNo() throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        let other = try landed.desk.git(["rev-parse", "HEAD^"])
        try landed.desk.answer(landed.sha, pulls: [.init(head: other)])
        try landed.desk.answer(other, [landed.run])
        expectNo(try landed.asked(), "has another tree")
    }

    @Test(
        "only the one pull request that landed the commit counts",
        arguments: ["none", "unmerged", "other-base", "other-commit", "two"]
    )
    func otherPullIsNo(_ shape: String) throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        var pull = Desk.Pull(head: landed.head)
        switch shape {
        case "unmerged": pull.merged = false
        case "other-base": pull.base = "release/3.0.0"
        case "other-commit": pull.commit = landed.head
        default: break
        }
        let pulls =
            shape == "none" ? [] : shape == "two" ? [pull, pull] : [pull]
        try landed.desk.answer(landed.sha, pulls: pulls)
        expectNo(try landed.asked(), "merged pull requests")
    }

    /// A dispatch or a push on the branch is not the pull request's
    /// run, and an older green one no answer to a newer red.
    @Test(
        "only the newest pull request run counts",
        arguments: ["push", "workflow_dispatch", "older"]
    )
    func otherRunIsNo(_ shape: String) throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        var run = landed.run
        var runs = [run]
        if shape == "older" {
            run.number = 2
            run.jobs["Test Core"] = "failure"
            runs = [landed.run, run]
        } else {
            runs[0].event = shape
        }
        try landed.desk.answer(landed.head, runs)
        expectNo(
            try landed.desk.ciPassed(Self.ask, "HEAD"),
            shape == "older" ? "did not pass" : "has no CI run"
        )
    }

    @Test("GitHub not answering is no yes")
    func downIsNoVerdict() throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        try landed.desk.takeGitHubDown()
        #expect(try landed.asked().status == 3)
    }

    /// The release asks about main's run. A skip by the pull
    /// request's word is judged on that pull request again, never on
    /// the parent, which passes here.
    @Test(
        "a release re-asks the pull request main trusted",
        arguments: [("success", Int32(0)), ("failure", 1)]
    )
    func releaseAsksAgain(_ suite: String, _ status: Int32) throws {
        var landed = try Landed()
        defer { landed.desk.remove() }
        let parent = try landed.desk.git(["rev-parse", "HEAD^"])
        let green = Desk.Run(jobs: Desk.jobs(suite: "success"))
        try landed.desk.answer(parent, [green])
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        landed.run.jobs = Desk.jobs(suite: suite, release: "skipped")
        try landed.desk.answer(landed.head, [landed.run])
        for marks in [[], [Desk.ignored]] {
            let skipped = Desk.Run(
                jobs: Desk.jobs(suite: "skipped", release: "success"),
                marks: [Desk.passedBefore] + marks
            )
            try landed.desk.answer(landed.sha, [skipped])
            let run = try landed.desk.ciPassed()
            #expect(run.status == status, "\(run.stdout)\(run.stderr)")
            if status != 0 {
                #expect(run.stderr.contains("gh workflow run ci.yml"))
            }
        }
    }

    /// The pull request never built for release (#4493), so its word
    /// ends at the suite: main's own job decides the rest, and its
    /// parent's, green here, never stands in.
    @Test(
        "a release needs main's own release build",
        arguments: [
            ("failure", "gh run rerun "), ("cancelled", "gh run rerun "),
            ("skipped", "gh workflow run ci.yml"),
            ("unfinished", "gh run watch "),
        ]
    )
    func releaseBuildIsMainsOwn(
        _ result: String,
        _ remedy: String
    ) throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        let parent = try landed.desk.git(["rev-parse", "HEAD^"])
        try landed.desk.answer(
            parent,
            [.init(jobs: Desk.jobs(suite: "success"))]
        )
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        try landed.desk.answer(landed.head, [landed.run])
        var run = Desk.Run(
            jobs: Desk.jobs(suite: "skipped", release: result),
            marks: [Desk.passedBefore]
        )
        if result == "unfinished" {
            run.status = "in_progress"
            run.jobs[Desk.releaseJob] = .some(nil)
        }
        try landed.desk.answer(landed.sha, [run])
        let cut = try landed.desk.ciPassed()
        #expect(cut.status == 1, "\(cut.stdout)")
        #expect(cut.stderr.contains(remedy), "\(cut.stderr)")
    }

    /// The release stands on an ignored-paths commit above the one
    /// the pull request answers for, so its tree is that one's.
    @Test("a skip on ignored paths reaches a trusted commit below it")
    func ignoredAboveTrustedPasses() throws {
        let landed = try Landed()
        defer { landed.desk.remove() }
        let top = try landed.desk.land("image")
        for (sha, mark) in [
            (top, Desk.ignored), (landed.sha, Desk.passedBefore),
        ] {
            let skipped = Desk.Run(
                jobs: Desk.jobs(
                    suite: "skipped",
                    release: mark == Desk.ignored ? "skipped" : "success"
                ),
                marks: [mark]
            )
            try landed.desk.answer(sha, [skipped])
        }
        try landed.desk.answer(
            landed.sha,
            pulls: [.init(head: landed.head)]
        )
        try landed.desk.answer(landed.head, [landed.run])
        let run = try landed.desk.ciPassed()
        #expect(run.status == 0, "\(run.stderr)")
    }
}

import Foundation
import Testing

/// `scripts/rerun-lost-jobs` starts a CI run again only when every
/// job that failed was one GitHub had no Mac for (#4532). A wrong yes
/// hides a red test behind a second try, or cancels a newer push's
/// run, so everything but a proven loss leaves the run alone. The
/// answers have the API's shape, read from run 52861131396.
@Suite("rerun-lost-jobs starts lost jobs again, and nothing else")
struct RerunLostJobsTests {
    private static let judge = "Build, Lint & Test"
    private static let noMac =
        "The job was not acquired by Runner of type hosted even after "
        + "multiple attempts"

    private struct Job {
        var name = "Test Core"
        var conclusion = "cancelled"
        var steps = 0
        var note: String? = RerunLostJobsTests.noMac
        static let judge = Job(
            name: RerunLostJobsTests.judge,
            conclusion: "failure",
            steps: 1,
            note: nil
        )
        static let passed = Job(
            name: "Build, Lint & Test GUI",
            conclusion: "success",
            steps: 9,
            note: nil
        )
    }

    private struct Scene {
        var event = "push"
        var branch = "feat/x"
        var status = "completed"
        var conclusion = "failure"
        var attempt = 1
        var jobs = [Job.passed, Job(), Job.judge]
        /// Open pull requests as branch, owner and head commit.
        var pulls = [("feat/x", "kiwi", "aaa")]
    }

    /// The script's run over a fake `gh`, and whether it asked for
    /// the rerun.
    private func run(
        _ scene: Scene,
        without missing: String? = nil,
        failures: Int = 0
    ) throws -> (result: ScriptRun, reran: Bool) {
        let files = FileManager.default
        let root =
            testTemporaryDirectory
            .appendingPathComponent("rerun-\(UUID().uuidString)")
        defer { try? files.removeItem(at: root) }
        try files.createDirectory(
            at: root,
            withIntermediateDirectories: true
        )
        func answer(_ path: String, _ json: Any) throws {
            let name = path.map { "/?=&".contains($0) ? "_" : "\($0)" }
            try JSONSerialization.data(withJSONObject: json)
                .write(to: root.appendingPathComponent(name.joined()))
        }
        try answer(
            "actions/runs/7",
            [
                "status": scene.status, "conclusion": scene.conclusion,
                "event": scene.event, "run_attempt": scene.attempt,
                "head_branch": scene.branch, "head_sha": "aaa",
                "head_repository": ["owner": ["login": "kiwi"]],
            ] as [String: Any]
        )
        // Two pages, so a reader of the first alone misses a job.
        let jobs = scene.jobs.enumerated().map { index, job in
            [
                "id": index, "name": job.name, "conclusion": job.conclusion,
                "steps": (0..<job.steps).map { ["number": $0] },
            ] as [String: Any]
        }
        try answer(
            "actions/runs/7/jobs?per_page=100",
            [
                ["jobs": Array(jobs.prefix(1))],
                ["jobs": Array(jobs.dropFirst())],
            ]
        )
        for (index, job) in scene.jobs.enumerated() {
            try answer(
                "check-runs/\(index)/annotations?per_page=100",
                [job.note.map { [["message": $0]] } ?? []]
            )
        }
        try answer(
            "pulls?state=open&per_page=100",
            [
                scene.pulls.map { branch, owner, sha in
                    [
                        "head": [
                            "ref": branch, "sha": sha,
                            "user": ["login": owner],
                        ]
                    ]
                }
            ]
        )
        if let missing {
            try files.removeItem(at: root.appendingPathComponent(missing))
        }
        let gh = root.appendingPathComponent("gh")
        // The path is the last argument; every list must be paged.
        try """
        #!/bin/sh
        for path; do :; done
        path="${path#'repos/{owner}/{repo}/'}"
        case "$*" in
            "api --method POST "*)
                [ "$path" = actions/runs/7/rerun-failed-jobs ] || exit 1
                touch '\(root.path)/reran'; exit 0 ;;
            "api --paginate --slurp "*"?"*) ;;
            "api repos/"*"?"*) echo "not paged: $*" >&2; exit 1 ;;
            "api repos/"*) ;;
            *) echo "unexpected: $*" >&2; exit 1 ;;
        esac
        n="$(cat '\(root.path)/failures' 2>/dev/null || echo 0)"
        if [ "$n" -lt \(failures) ]; then
            echo $((n + 1)) > '\(root.path)/failures'
            echo 'HTTP 502' >&2; exit 1
        fi
        cat '\(root.path)'/"$(printf %s "$path" | tr '/?=&' '____')"
        """.write(to: gh, atomically: true, encoding: .utf8)
        try files.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: gh.path
        )
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] =
            root.path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        environment["KIWIDESK_RERUN_READ_WAIT"] = "0"
        let result = try runPythonScript(
            at: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/rerun-lost-jobs"),
            arguments: ["7"],
            environment: environment
        )
        let mark = root.appendingPathComponent("reran").path
        return (result, files.fileExists(atPath: mark))
    }

    @Test(
        "lost jobs start again",
        arguments: [
            "push", "pull_request", "several", "fourth-try", "main-by-hand",
        ]
    )
    func lostJobsStartAgain(_ shape: String) throws {
        var scene = Scene()
        switch shape {
        case "pull_request": scene.event = shape
        case "several": scene.jobs = [Job(), Job(), Job.judge]
        case "fourth-try": scene.attempt = 4
        case "main-by-hand":
            scene.event = "workflow_dispatch"
            scene.branch = "main"
        // A pushed commit has no pull request to ask about.
        default: scene.pulls = []
        }
        let (result, reran) = try run(scene)
        #expect(result.status == 0, "\(result.stderr)")
        #expect(reran, "\(result.stdout)")
    }

    @Test(
        "every other run is left alone",
        arguments: [
            "red-beside-lost", "red-alone", "judge-alone", "timed-out",
            "stopped-by-hand", "ran-a-step", "running", "passed", "superseded",
            "fifth-try", "closed", "newer-push", "other-owner",
            "branch-by-hand",
        ]
    )
    func otherRunsAreLeftAlone(_ shape: String) throws {
        var scene = Scene()
        let red = Job(name: "Test GUI", conclusion: "failure", steps: 9)
        switch shape {
        case "red-beside-lost": scene.jobs = [Job(), red, Job.judge]
        case "red-alone": scene.jobs = [red, Job.judge]
        case "judge-alone": scene.jobs = [Job.passed, Job.judge]
        case "timed-out": scene.jobs = [Job(conclusion: "timed_out")]
        case "stopped-by-hand":
            scene.jobs = [Job(note: "The run was canceled by @kiwi.")]
        case "ran-a-step": scene.jobs = [Job(steps: 3)]
        case "running": scene.status = "in_progress"
        case "passed": scene.conclusion = "success"
        case "superseded": scene.conclusion = "cancelled"
        case "fifth-try": scene.attempt = 5
        case "closed":
            scene.event = "pull_request"
            scene.pulls = [("feat/y", "kiwi", "aaa")]
        case "newer-push":
            scene.event = "pull_request"
            scene.pulls = [("feat/x", "kiwi", "bbb")]
        case "other-owner":
            scene.event = "pull_request"
            scene.pulls = [("feat/x", "fork", "aaa")]
        case "branch-by-hand": scene.event = "workflow_dispatch"
        default: Issue.record("no scene \(shape)")
        }
        let (result, reran) = try run(scene)
        #expect(result.status == 0, "\(result.stderr)")
        #expect(result.stdout.contains("left alone"), "\(result.stdout)")
        #expect(!reran, "\(result.stdout)")
    }

    @Test(
        "GitHub not answering starts nothing",
        arguments: [
            "actions_runs_7", "actions_runs_7_jobs_per_page_100",
            "check-runs_1_annotations_per_page_100",
        ]
    )
    func noAnswerStartsNothing(_ missing: String) throws {
        let (result, reran) = try run(Scene(), without: missing)
        #expect(result.status == 1, "\(result.stdout)")
        #expect(!reran)
    }

    /// Nothing calls the script again for the same try.
    @Test("a read is repeated twice", arguments: [(2, true), (3, false)])
    func readsAreRepeated(_ failures: Int, _ starts: Bool) throws {
        let (result, reran) = try run(Scene(), failures: failures)
        #expect((result.status == 0) == starts, "\(result.stderr)")
        #expect(reran == starts)
    }

    /// The names the script and the workflow share with ci.yml, and
    /// the checkout that keeps a pull request's code from the token.
    @Test("the workflow listens to ci.yml and runs main's script")
    func workflowIsWired() throws {
        let ci = try workflowSource("ci.yml")
        #expect(ci.hasPrefix("name: CI\n"))
        let block = try #require(
            CiPathFilterTests.jobBlock("build-lint-test", in: ci)
        )
        #expect(block.contains("\n    name: \(Self.judge)\n"))
        let script = try String(
            contentsOf: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/rerun-lost-jobs"),
            encoding: .utf8
        )
        #expect(script.contains("\nJUDGE = \"\(Self.judge)\"\n"))
        let yaml = try workflowSource("rerun-lost-jobs.yml")
        for needle in [
            "\n  workflow_run:\n    workflows: [CI]\n"
                + "    types: [completed]\n",
            "\n  actions: write\n",
            "\n  checks: read\n",
            "\n  pull-requests: read\n",
            "\n    if: github.event.workflow_run.conclusion == 'failure'\n",
            "\n          ref: main\n",
            "\n          RUN: ${{ github.event.workflow_run.id }}\n",
            "\n        run: scripts/rerun-lost-jobs \"$RUN\"",
        ] {
            #expect(yaml.contains(needle), "missing: \(needle)")
        }
        #expect(yaml.components(separatedBy: "\n  workflow").count == 2)
    }
}

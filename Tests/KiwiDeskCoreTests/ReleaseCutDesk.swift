import Foundation
import Testing

/// A scratch repository with a bare `origin`, the real release
/// scripts copied in, and stubs on PATH for `gh`, `swift` and the
/// lint, so a cut runs whole and reaches nothing outside it
/// (#4101). The stubs append to `steps`; `gh` answers from the
/// files `answer` writes and refuses any request it does not know.
struct ReleaseCutDesk {
    static let versionFile =
        "Sources/KiwiDeskCore/App/KiwiDeskVersion.swift"
    static let suiteJobs = ["Build, Lint & Test GUI", "Test Core"]
    static let releaseJob = "Release Build"
    static let filterJob = "Detect relevant changes"
    /// The marks the filter job leaves, as `ci-passed` reads them.
    static let ignored = "Skipped, only ignored paths changed"
    static let passedBefore = "Skipped, a pull request passed this tree"
    static let headsOwn = "Tested tree is the head's own"

    /// One CI run as GitHub lists it.
    struct Run {
        var event = "push"
        var branch = "main"
        var number = 1
        var status = "completed"
        /// Each job's conclusion; a job still going has none.
        var jobs: [String: String?]
        /// The filter job's marks that ran; the others show skipped.
        var marks: [String] = []
        /// The job that lists them.
        var markedJob = ReleaseCutDesk.filterJob
    }

    /// A pull request as GitHub lists it for the commit it landed.
    struct Pull {
        var head: String
        var base = "main"
        var merged = true
        /// Nil for the commit asked about.
        var commit: String?
    }

    let root: URL
    var repo: URL { root.appendingPathComponent("repo") }
    var answers: URL { root.appendingPathComponent("gh") }
    private var bin: URL { root.appendingPathComponent("bin") }
    private var log: URL { root.appendingPathComponent("steps") }

    init() throws {
        root =
            testTemporaryDirectory
            .appendingPathComponent("cut-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        let real = scriptFixtureRepoRoot()
        let files = FileManager.default
        for dir in ["repo/scripts", "gh", "bin"] {
            try files.createDirectory(
                at: root.appendingPathComponent(dir),
                withIntermediateDirectories: true
            )
        }
        for name in ["release.sh", "ci-passed", "bump-version.sh"] {
            try files.copyItem(
                at: real.appendingPathComponent("scripts/\(name)"),
                to: repo.appendingPathComponent("scripts/\(name)")
            )
        }
        let version = repo.appendingPathComponent(Self.versionFile)
        try files.createDirectory(
            at: version.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try files.copyItem(
            at: real.appendingPathComponent(Self.versionFile),
            to: version
        )
        try stub(
            repo.appendingPathComponent("scripts/lint.sh"),
            stepBody("lint")
        )
        try stub(
            bin.appendingPathComponent("swift"),
            stepBody("swift $*")
        )
        try stub(bin.appendingPathComponent("gh"), ghBody)
        // ci.yml's Ubuntu has it, a Mac does not.
        try stub(
            bin.appendingPathComponent("timeout"),
            "shift; exec \"$@\""
        )
        try git(["init", "-q", "-b", "main"])
        try git(["add", "-A"])
        try git(["commit", "-q", "-m", "base"])
        try git(["init", "-q", "--bare", "../origin.git"])
        try git(["remote", "add", "origin", "../origin.git"])
        try git(["push", "-q", "origin", "main"])
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    /// The exact endpoints `ci-passed` may read, and the calls
    /// `release.sh` makes itself.
    private var ghBody: String {
        """
        dir='\(answers.path)'
        [ -f "$dir/down" ] && { echo 'HTTP 502' >&2; exit 1; }
        [ -f "$dir/torn" ] && trap 'exit 1' EXIT
        case "$1 $2" in
            "auth status") exit 0 ;;
            "issue list") echo 0; exit 0 ;;
            "pr create") exit 0 ;;
            "api --paginate") [ "$3" = --slurp ] || exit 1 ;;
            *) exit 1 ;;
        esac
        base='repos/{owner}/{repo}/actions'
        commits='repos/{owner}/{repo}/commits'
        case "$4" in
            "$base/workflows/ci.yml/runs?head_sha="*)
                sha="${4#*head_sha=}"
                cat "$dir/runs-${sha%%&*}" 2>/dev/null ||
                    echo '[{"workflow_runs":[]}]' ;;
            "$base/runs/"*"/jobs?filter=latest&"*)
                id="${4#"$base/runs/"}"
                cat "$dir/jobs-${id%%/*}" ;;
            "$commits/"*"/pulls")
                sha="${4#"$commits/"}"; sha="${sha%%/*}"
                rm "$dir/late-$sha" 2>/dev/null && { echo '[[]]'; exit; }
                cat "$dir/pulls-$sha" 2>/dev/null || echo '[[]]' ;;
            'repos/{owner}/{repo}/git/commits/'*)
                tree="$(git rev-parse --verify "${4##*/}^{tree}")" || exit 1
                printf '[{"tree":{"sha":"%s"}}]' "$tree" ;;
            *) exit 1 ;;
        esac
        """
    }

    private var failing: URL { root.appendingPathComponent("failing") }

    /// Logs the step, then fails if `fail` named it.
    private func stepBody(_ step: String) -> String {
        """
        step="\(step)"
        echo "$step" >> '\(log.path)'
        ! grep -qxF -- "$step" '\(failing.path)' 2>/dev/null
        """
    }

    /// Makes one gate step fail, named as `steps` logs it.
    func fail(_ step: String) throws {
        try Data((step + "\n").utf8).write(to: failing)
    }

    private func stub(_ url: URL, _ body: String) throws {
        try "#!/bin/sh\n\(body)\n".write(
            to: url,
            atomically: true,
            encoding: .utf8
        )
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: url.path
        )
    }

    /// No developer identity, hook or signing key reaches the
    /// scratch repository.
    var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = bin.path + ":" + (env["PATH"] ?? "/usr/bin:/bin")
        env["HOME"] = root.path
        env["GIT_CONFIG_GLOBAL"] = "/dev/null"
        env["GIT_CONFIG_SYSTEM"] = "/dev/null"
        env["KIWIDESK_CI_LINK_WAIT"] = "0"
        for role in ["AUTHOR", "COMMITTER"] {
            env["GIT_\(role)_NAME"] = "t"
            env["GIT_\(role)_EMAIL"] = "t@t"
        }
        return env
    }

    @discardableResult
    func git(_ arguments: [String]) throws -> String {
        let run = try spawn(
            "/usr/bin/git",
            arguments,
            environment: environment,
            currentDirectory: repo
        )
        try #require(run.status == 0, "git \(arguments): \(run.stderr)")
        return run.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Commits a change to `path` on `main`, pushes it, and
    /// returns its sha.
    @discardableResult
    func land(_ path: String) throws -> String {
        try "x".write(
            to: repo.appendingPathComponent(path),
            atomically: true,
            encoding: .utf8
        )
        try git(["add", "-A"])
        try git(["commit", "-q", "-m", path])
        try git(["push", "-q", "origin", "main"])
        return try git(["rev-parse", "HEAD"])
    }

    /// Makes `gh` list `runs` for `sha`, in the order given, one
    /// entry to a page, so a reader of the first page alone fails.
    func answer(_ sha: String, _ runs: [Run]) throws {
        var listed: [[String: Any]] = []
        for (index, run) in runs.enumerated() {
            let id = "\(sha.prefix(8))\(index)"
            listed.append([
                "id": id, "event": run.event,
                "head_branch": run.branch, "run_number": run.number,
                "status": run.status,
            ])
            let jobs = run.jobs.map { name, conclusion in
                [
                    "name": name,
                    "status": conclusion == nil
                        ? "in_progress" : "completed",
                    "conclusion": conclusion ?? NSNull(),
                    "steps": name == run.markedJob
                        ? Self.steps(marks: run.marks) : [],
                ] as [String: Any]
            }
            try write(jobs.map { ["jobs": [$0]] }, to: "jobs-\(id)")
        }
        try write(
            listed.map { ["workflow_runs": [$0]] },
            to: "runs-\(sha)"
        )
    }

    private static func steps(marks: [String]) -> [[String: String]] {
        [ignored, passedBefore, headsOwn].map {
            [
                "name": $0,
                "conclusion": marks.contains($0) ? "success" : "skipped",
            ]
        }
    }

    /// Makes `gh` name `pulls` as the ones holding `sha`; `late`
    /// leaves the first request without them.
    func answer(_ sha: String, pulls: [Pull], late: Bool = false) throws {
        let listed = pulls.enumerated().map { index, pull in
            [
                "number": index + 1,
                "merged_at": pull.merged ? "2026-12-20" : NSNull(),
                "merge_commit_sha": pull.commit ?? sha,
                "head": ["sha": pull.head], "base": ["ref": pull.base],
            ] as [String: Any]
        }
        try write(listed.map { [$0] }, to: "pulls-\(sha)")
        if late { try write([[]] as [[Int]], to: "late-\(sha)") }
    }

    private func write(_ value: Any, to name: String) throws {
        try JSONSerialization.data(withJSONObject: value)
            .write(to: answers.appendingPathComponent(name))
    }

    /// Every later `gh` call fails, as with no network.
    func takeGitHubDown() throws {
        try Data().write(to: answers.appendingPathComponent("down"))
    }

    /// Fails every request after a readable first part of the answer.
    func tearAnswers() throws {
        try Data().write(to: answers.appendingPathComponent("torn"))
    }

    /// A run's jobs, with the suite's all ending in `conclusion` and
    /// the release build too, unless `release` names its own.
    static func jobs(
        suite conclusion: String?,
        release: String? = nil,
        filter: String = "success"
    ) -> [String: String?] {
        var jobs: [String: String?] = [filterJob: filter]
        // Green whatever the suite did, which is the trap.
        jobs["Build, Lint & Test"] = "success"
        for name in suiteJobs { jobs[name] = .some(conclusion) }
        jobs[releaseJob] = .some(release ?? conclusion)
        return jobs
    }

    func ciPassed(_ arguments: String...) throws -> ScriptRun {
        try spawn(
            repo.appendingPathComponent("scripts/ci-passed").path,
            arguments.isEmpty ? ["HEAD"] : arguments,
            environment: environment,
            currentDirectory: repo
        )
    }

    func cut(_ options: [String] = []) throws -> ScriptRun {
        try? FileManager.default.removeItem(at: log)
        return try spawn(
            "/bin/bash",
            [
                repo.appendingPathComponent("scripts/release.sh").path,
                "99.0.0", "--yes", "--no-image",
            ] + options,
            environment: environment,
            currentDirectory: repo
        )
    }

    /// The gate steps the last `cut` ran, in order.
    var steps: [String] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "")
            .split(separator: "\n").map(String.init)
    }

    /// The tree phase A recorded for phase B, if any.
    var record: String? {
        try? String(
            contentsOf: repo.appendingPathComponent(
                ".git/kiwidesk-release-verified"
            ),
            encoding: .utf8
        ).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

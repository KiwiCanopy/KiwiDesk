import Foundation
import Testing

/// `scripts/mutate` proves guards without losing uncommitted work:
/// it refuses a tree that differs from HEAD and restores every
/// mutated file from its own bytes. Each test runs the real script
/// in a throwaway git repository, with a shell script printing what
/// `swift test` prints, so none is spawned.
@Suite("Mutation harness")
struct MutateScriptTests {
    let script = scriptFixtureRepoRoot()
        .appendingPathComponent("scripts/mutate")

    /// A committed repo holding `a.txt` = "alpha\n" and a spec that
    /// mutates "alpha" to "beta".
    func makeRepo() throws -> URL {
        let repo = testTemporaryDirectory.appendingPathComponent(
            "mutate-\(UUID().uuidString)"
        )
        try FileManager.default.createDirectory(
            at: repo,
            withIntermediateDirectories: true
        )
        try "alpha\n".write(
            to: repo.appendingPathComponent("a.txt"),
            atomically: true,
            encoding: .utf8
        )
        for args in [
            ["init", "-q"],
            ["add", "a.txt"],
            [
                "-c", "user.name=t", "-c", "user.email=t@t",
                "commit", "-qm", "seed",
            ],
        ] {
            try spawn("/usr/bin/git", args, currentDirectory: repo)
        }
        let spec = """
            [{"name": "alpha off", "file": "a.txt", "old": "alpha",
              "new": "beta", "filter": "alpha"}]
            """
        try spec.write(
            to: repo.appendingPathComponent("spec.json"),
            atomically: true,
            encoding: .utf8
        )
        try fault(repo, Self.failed, status: 1)
        return repo
    }

    private static let passed =
        "Test run with 1 test in 1 suite passed after 0.1 seconds."
    private static let failed =
        "Test run with 1 test in 1 suite failed after 0.1 seconds "
        + "with 1 issue."

    /// `guard.sh <text>` passes while a.txt holds the text, and else
    /// prints `output` and exits `status`.
    func fault(
        _ repo: URL,
        _ output: String,
        status: Int
    ) throws {
        try """
        if grep -q "$1" a.txt; then echo '\(Self.passed)'; exit 0; fi
        cat <<'END'
        \(output)
        END
        exit \(status)
        """.write(
            to: repo.appendingPathComponent("guard.sh"),
            atomically: true,
            encoding: .utf8
        )
    }

    func run(
        _ repo: URL,
        testCmd: String = "sh guard.sh {filter}",
        _ more: [String] = [],
        environment: [String: String] = [:]
    ) throws -> ScriptRun {
        try spawn(
            "/usr/bin/env",
            [
                "python3", script.path, "spec.json",
                "--test-cmd", testCmd,
            ] + more,
            environment: childEnvironment(environment),
            currentDirectory: repo
        )
    }

    /// The suite's own run may hold the gate.
    func childEnvironment(_ more: [String: String]) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["KIWIDESK_GATE_LOCK_HELD"] = nil
        env["KIWIDESK_GATE_WAIT"] = nil
        env["KIWIDESK_MUTATE_SLOT"] = nil
        env["KIWIDESK_MUTANT"] = nil
        env["KIWIDESK_MUTANT_REACHED"] = nil
        return env.merging(more) { $1 }
    }

    func contents(_ repo: URL) throws -> String {
        try String(
            contentsOf: repo.appendingPathComponent("a.txt"),
            encoding: .utf8
        )
    }

    @Test("an uncommitted edit refuses the run and survives it")
    func dirtyTreeRefuses() throws {
        let repo = try makeRepo()
        try "alpha\nwork in progress\n".write(
            to: repo.appendingPathComponent("a.txt"),
            atomically: true,
            encoding: .utf8
        )
        let result = try run(repo)
        #expect(result.status == 2)
        #expect(result.stderr.contains("refusing to mutate"))
        #expect(try contents(repo) == "alpha\nwork in progress\n")
    }

    @Test("a guard that reds is reported and the file restored")
    func redGuardRestores() throws {
        let repo = try makeRepo()
        let result = try run(repo)
        #expect(result.status == 0, "\(result.stderr)")
        #expect(result.stdout.contains("alpha off  red"))
        #expect(try contents(repo) == "alpha\n")
        let head = try spawn(
            "/usr/bin/git",
            ["rev-parse", "HEAD"],
            currentDirectory: repo
        ).stdout
        #expect(result.stderr.hasSuffix("mutate: ran on \(head)"))
    }

    /// A prover redirects both streams, and Python holds stdout back.
    @Test("in one file the commit comes after the verdicts")
    func oneLogEndsWithTheCommit() throws {
        let repo = try makeRepo()
        _ = try spawn(
            "/bin/sh",
            [
                "-c",
                "python3 \"$0\" spec.json --test-cmd "
                    + "'sh guard.sh {filter}' > log 2>&1",
                script.path,
            ],
            environment: childEnvironment([:]),
            currentDirectory: repo
        )
        let log = try String(
            contentsOf: repo.appendingPathComponent("log"),
            encoding: .utf8
        ).split(separator: "\n")
        #expect(log.last?.hasPrefix("mutate: ran on ") == true)
        #expect(log.dropLast().last == "alpha off  red")
    }

    @Test("a HEAD that moved gives no verdict")
    func movedHeadRefuses() throws {
        let repo = try makeRepo()
        let commit =
            "git -c user.name=t -c user.email=t@t commit -q "
            + "--allow-empty -m next; sh guard.sh {filter}"
        let result = try run(repo, testCmd: commit)
        #expect(result.status == 4)
        #expect(result.stdout.isEmpty)
        #expect(result.stderr.contains("HEAD moved"))
    }

    /// Whose failure it was is the reader's to judge, so no test may
    /// push another out of the log.
    @Test("a red names every failed test once")
    func redNamesEachTest() throws {
        let repo = try makeRepo()
        let noise = String(
            repeating: "x Test \"other\" recorded an issue at A:1:1\n",
            count: 9
        )
        try fault(
            repo,
            noise + "x Test \"own\" recorded an issue at B:2:2\n"
                + Self.failed,
            status: 1
        )
        let log = try run(repo).stderr
        #expect(log.contains("2 failed test(s)"))
        #expect(log.components(separatedBy: "at A:1:1").count == 2)
        #expect(log.contains("Test \"own\" recorded an issue at B:2:2"))
    }

    /// The mutant's run left something behind, so its red may come
    /// from that and not from the mutation.
    @Test("a red that outlives its mutation proves nothing")
    func lastingRedIsUnsteady() throws {
        let repo = try makeRepo()
        try """
        grep -q "$1" a.txt || touch stuck
        [ -e stuck ] || { echo '\(Self.passed)'; exit 0; }
        echo '\(Self.failed)'
        exit 1
        """.write(
            to: repo.appendingPathComponent("guard.sh"),
            atomically: true,
            encoding: .utf8
        )
        let result = try run(repo)
        #expect(result.status == 1)
        #expect(result.stdout == "alpha off  UNSTEADY\n")
        #expect(try contents(repo) == "alpha\n")
    }

    @Test("a guard that stays green fails the run, file restored")
    func greenGuardFails() throws {
        let repo = try makeRepo()
        try fault(repo, Self.passed, status: 0)
        let result = try run(repo)
        #expect(result.status == 1)
        #expect(result.stdout.contains("alpha off  GREEN"))
        #expect(try contents(repo) == "alpha\n")
    }

    @Test("an empty replacement deletes the text")
    func deletionIsAMutation() throws {
        let repo = try makeRepo()
        let spec = """
            [{"name": "alpha off", "file": "a.txt", "old": "alpha",
              "new": "", "filter": "alpha"}]
            """
        try spec.write(
            to: repo.appendingPathComponent("spec.json"),
            atomically: true,
            encoding: .utf8
        )
        let result = try run(repo)
        #expect(result.status == 0, "\(result.stderr)")
        #expect(result.stdout.contains("alpha off  red"))
        #expect(try contents(repo) == "alpha\n")
    }

    /// Only a failed test proves a guard; a run that failed for
    /// another reason says nothing about it (#4127).
    @Test(
        "a run in which no test failed is unproven",
        arguments: [
            ("==> gate still busy after 1800s; gave up", 75, "NO-SLOT"),
            (
                "error: Process 'x' exited with unexpected signal code 5",
                1, "CRASHED"
            ),
            (
                passed + "\nerror: Exited with unexpected signal code 9",
                1, "CRASHED"
            ),
            ("Killed: 9", 137, "CRASHED"),
            ("error: x.json is not a look file", 1, "CRASHED"),
            ("error: Build failed", 1, "BUILD-BROKE"),
            ("a:1:2: \u{1B}[1;31merror: \u{1B}[0mno", 1, "BUILD-BROKE"),
            ("A.swift:3: Fatal error: boom", 1, "CRASHED"),
            ("text: \(failed)", 1, "CRASHED"),
            ("a.swift:1:1: error: cannot find 'x'", 1, "BUILD-BROKE"),
            (passed + "\na.swift:1:2: error: quoted", 1, "CRASHED"),
            ("", 0, "NO-TESTS"),
            (
                "Test run with 0 tests in 0 suites passed after 0.1 s.",
                0, "NO-TESTS"
            ),
        ]
    )
    func unprovenRunFails(
        _ output: String,
        _ status: Int,
        _ verdict: String
    ) throws {
        let repo = try makeRepo()
        try fault(repo, output, status: status)
        let result = try run(repo)
        #expect(result.status == 1)
        #expect(result.stdout.contains("alpha off  \(verdict)\n"))
        #expect(
            output.isEmpty || result.stderr.contains(output),
            "\(result.stderr)"
        )
        #expect(try contents(repo) == "alpha\n")
    }

    /// `swift test` prints the arguments of a case, so a passing run
    /// may name a crash.
    @Test("a passing run that mentions a crash is green")
    func mentionedCrashIsGreen() throws {
        let repo = try makeRepo()
        try fault(
            repo,
            "case: error: unexpected signal code 5\n" + Self.passed,
            status: 0
        )
        let result = try run(repo)
        #expect(result.stdout.contains("alpha off  GREEN\n"))
    }

    /// A crash in one test product does not take back another's
    /// failed test.
    @Test("a failed test beside a crash still proves")
    func failureBesideCrashProves() throws {
        let repo = try makeRepo()
        try fault(
            repo,
            Self.failed + "\nerror: unexpected signal code 5",
            status: 1
        )
        let result = try run(repo)
        #expect(result.status == 0, "\(result.stderr)")
    }

    @Test(
        "a baseline that is red or runs no test refuses to prove",
        arguments: ["false", "true"]
    )
    func badBaselineRefuses(_ testCmd: String) throws {
        let repo = try makeRepo()
        let result = try run(repo, testCmd: testCmd)
        #expect(result.status == 3)
        #expect(!result.stderr.contains("ran on"))
        #expect(try contents(repo) == "alpha\n")
    }
}

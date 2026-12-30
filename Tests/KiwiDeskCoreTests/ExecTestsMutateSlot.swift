import Foundation
import Testing

/// How `scripts/mutate` holds and gives back the gate slot (#4127),
/// on `MutateScriptTests`' fixture repo. Named into the `ExecTests`
/// partition: it holds real child processes.
@Suite("Mutation harness shares the gate slot")
struct ExecTestsMutateSlot {
    private let harness = MutateScriptTests()

    /// The gate stand-in writes what a.txt held at each request,
    /// locks in a child as the real one does, and refuses as a
    /// timed-out gate does while `busy` exists. `rows` is how many of
    /// the two mutations the spec lists.
    func makeGatedRepo(rows: Int = 2) throws -> URL {
        let repo = try harness.makeRepo()
        let scripts = repo.appendingPathComponent("scripts")
        try FileManager.default.createDirectory(
            at: scripts,
            withIntermediateDirectories: true
        )
        let gate = scripts.appendingPathComponent("gate-lock")
        try """
        #!/bin/sh
        [ "$KIWIDESK_GATE_LOCK_HELD" = 1 ] && exec "$@"
        cat a.txt >> asked
        [ -e busy ] && exit 75
        ps -o nice= -p $$ > nice-outside
        exec 3<&0
        /usr/bin/lockf -k -t "${KIWIDESK_GATE_WAIT:-5}" gate "$@" <&3 &
        echo $! > waiter
        wait $!
        """.write(to: gate, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: gate.path
        )
        let spec = [("one", "beta"), ("two", "gamma")].prefix(rows).map {
            """
            {"name": "\($0)", "file": "a.txt", "old": "alpha",
             "new": "\($1)", "filter": "alpha"}
            """
        }
        try "[\(spec.joined(separator: ","))]".write(
            to: repo.appendingPathComponent("spec.json"),
            atomically: true,
            encoding: .utf8
        )
        return repo
    }

    private func asked(_ repo: URL) -> String {
        let file = repo.appendingPathComponent("asked")
        return (try? String(contentsOf: file, encoding: .utf8)) ?? ""
    }

    static let gated = "./scripts/gate-lock sh guard.sh {filter}"

    /// The stand-in gates above cannot say whether the real one still
    /// lets its holder speak first.
    @Test("a list takes its slot from the real gate-lock")
    func realGateGivesSlot() throws {
        let repo = try makeGatedRepo()
        let gate = repo.appendingPathComponent("scripts/gate-lock")
        try FileManager.default.removeItem(at: gate)
        try FileManager.default.copyItem(
            at: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/gate-lock"),
            to: gate
        )
        let result = try harness.run(
            repo,
            testCmd: Self.gated,
            environment: ["KIWIDESK_GATE_DIR": repo.path]
        )
        #expect(result.status == 0, "\(result.stderr)")
        #expect(result.stdout == "one  red\ntwo  red\n")
    }

    /// No request may find the file mutated: a wait can last half an
    /// hour, and other sessions read the tree.
    @Test(
        "a list shares a slot until its time is up",
        arguments: [
            (["KIWIDESK_MUTATE_SLOT": "600"], 1),
            (["KIWIDESK_MUTATE_SLOT": "0"], 4),
            ([:], 1),
            (["KIWIDESK_GATE_LOCK_HELD": "1"], 0),
        ]
    )
    func listSharesSlot(
        _ environment: [String: String],
        _ requests: Int
    ) throws {
        let repo = try makeGatedRepo()
        let result = try harness.run(
            repo,
            testCmd: Self.gated,
            environment: environment
        )
        #expect(result.status == 0, "\(result.stderr)")
        #expect(
            asked(repo) == String(repeating: "alpha\n", count: requests)
        )
    }

    @Test("a gate that gives up leaves the whole list unproven")
    func refusedSlotIsUnproven() throws {
        let repo = try makeGatedRepo()
        try Data().write(to: repo.appendingPathComponent("busy"))
        let result = try harness.run(
            repo,
            testCmd: Self.gated,
            ["--no-baseline"]
        )
        #expect(result.status == 1)
        #expect(result.stdout == "one  NO-SLOT\ntwo  NO-SLOT\n")
        #expect(asked(repo) == "alpha\n")
        #expect(try harness.contents(repo) == "alpha\n")
    }

    /// The baseline and the mutant had their slot; the last request
    /// is the one that is refused.
    @Test("a red that could not run again is unproven")
    func refusedRerunIsUnproven() throws {
        let repo = try makeGatedRepo(rows: 1)
        try """
        case $(wc -l < asked) in *2) touch busy ;; esac
        if grep -q "$1" a.txt; then w=passed; else w=failed; fi
        echo "Test run with 1 test in 1 suite $w after 0.1 seconds."
        [ $w = passed ]
        """.write(
            to: repo.appendingPathComponent("guard.sh"),
            atomically: true,
            encoding: .utf8
        )
        let result = try harness.run(
            repo,
            testCmd: Self.gated,
            environment: ["KIWIDESK_MUTATE_SLOT": "0"]
        )
        #expect(result.status == 1)
        #expect(result.stdout == "one  NO-SLOT\n", "\(result.stderr)")
    }

    /// Python's `nice` stops at 19, where a gated suite gets to.
    @Test("a shared slot keeps the gate's low priority")
    func sharedSlotIsNice() throws {
        let repo = try makeGatedRepo()
        let guardScript = repo.appendingPathComponent("guard.sh")
        let body = try String(contentsOf: guardScript, encoding: .utf8)
        try ("ps -o nice= -p $$ > nice-inside\n" + body).write(
            to: guardScript,
            atomically: true,
            encoding: .utf8
        )
        let result = try harness.run(repo, testCmd: Self.gated)
        #expect(result.status == 0, "\(result.stderr)")
        let outside = try #require(try level(repo, "nice-outside"))
        #expect(try level(repo, "nice-inside") == min(outside + 10, 19))
    }

    private func level(_ repo: URL, _ name: String) throws -> Int? {
        let file = repo.appendingPathComponent(name)
        let text = try String(contentsOf: file, encoding: .utf8)
        return Int(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    @Test("a run inside a gate keeps the priority it has")
    func outerGateKeepsPriority() throws {
        let repo = try makeGatedRepo()
        try "ps -o nice= -p $$ > nice-inside".write(
            to: repo.appendingPathComponent("guard.sh"),
            atomically: true,
            encoding: .utf8
        )
        _ = try harness.run(
            repo,
            testCmd: Self.gated,
            ["--no-baseline"],
            environment: ["KIWIDESK_GATE_LOCK_HELD": "1"]
        )
        let own = Int(getpriority(PRIO_PROCESS, 0))
        #expect(try level(repo, "nice-inside") == own)
    }

    @Test("a run at the lowest priority still proves")
    func lowestPriorityProves() throws {
        let repo = try makeGatedRepo()
        let result = try spawn(
            "/usr/bin/nice",
            [
                "-n", "20", "python3", harness.script.path, "spec.json",
                "--test-cmd", Self.gated,
            ],
            environment: harness.childEnvironment([:]),
            currentDirectory: repo
        )
        #expect(result.status == 0, "\(result.stderr)")
    }
}

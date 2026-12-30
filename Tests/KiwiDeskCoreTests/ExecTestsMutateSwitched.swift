import Foundation
import Testing

/// `scripts/mutate --switched` (#4492) on a throwaway package whose
/// stand-in `swift` really compiles it, so a switch that does not
/// compile, or picks the wrong body, shows. Named into the `ExecTests`
/// partition: it holds real child processes.
@Suite("Mutation harness compiles a list once")
struct ExecTestsMutateSwitched {
    private let harness = MutateScriptTests()
    private let desk = MutateScopeDesk()

    private static let rule = """
        struct Rule {
            let limit = 3
            func size() -> Int {
                1 + 0
            }
            func name() -> String {
                let first = "a"
                func last() -> String { "b" }
                return first + last()
            }
            var isSmall: Bool { size() < 5 }
            func idle() -> Int { 9 }
        }

        """

    private static let main = """
        let rule = Rule()
        print("size=\\(rule.size()) name=\\(rule.name())")
        print("small=\\(rule.isSmall) limit=\\(rule.limit)")

        """

    /// Each suite checks one line of the program's output, but
    /// `ScanTests`, which reads the source. No suite runs `idle()`.
    private static let swift = """
        #!/bin/sh
        echo "$*" >> "$CALLS"
        built=1
        while [ $# -gt 0 ]; do
            case "$1" in
                --filter) suite="$2" ;;
                --skip-build) built=0 ;;
            esac
            shift
        done
        if [ "$built" = 1 ]; then
            swiftc -swift-version 6 -o binary "$PWD"/Sources/App/*.swift ||
                exit 1
        fi
        case "$suite" in
            "^$") exit 0 ;;
            SizeTests) ./binary | grep -q size=1 ;;
            NameTests) ./binary | grep -q name=ab ;;
            SmallTests) ./binary | grep -q small=true ;;
            LimitTests) ./binary | grep -q limit=3 ;;
            ScanTests) grep -q "{ 9 }" Sources/App/Rule.swift ;;
        esac && word=passed || word=failed
        echo "Test run with 1 test in 1 suite $word after 0.1 seconds."
        [ "$word" = passed ]
        """

    private func makeRepo() throws -> URL {
        let repo = testTemporaryDirectory.appendingPathComponent(
            "mutate-switched-\(UUID().uuidString)"
        )
        try desk.write(Self.rule, "Sources/App/Rule.swift", repo)
        try desk.write(Self.main, "Sources/App/main.swift", repo)
        try desk.write(
            "#!/bin/sh\nexec \"$@\"\n",
            "scripts/gate-lock",
            repo
        )
        try desk.write(Self.swift, "bin/swift", repo)
        let suites = ["Size", "Name", "Small", "Limit", "Scan", "Idle"]
        try desk.write(
            suites.map { "struct \($0)Tests {}\n" }.joined(),
            "Tests/AppTests/All.swift",
            repo
        )
        try FileManager.default.createDirectory(
            at: repo.appendingPathComponent("tmp"),
            withIntermediateDirectories: true
        )
        for args in [
            ["init", "-q"], ["add", "Sources", "Tests", "scripts"],
            [
                "-c", "user.name=t", "-c", "user.email=t@t",
                "commit", "-qm", "seed",
            ],
        ] {
            try spawn("/usr/bin/git", args, currentDirectory: repo)
        }
        return repo
    }

    private func prove(
        _ repo: URL,
        _ rows: [(name: String, filter: String, old: String, new: String)]
    ) throws -> (run: ScriptRun, builds: Int) {
        let spec = rows.map {
            [
                "name": $0.name, "file": "Sources/App/Rule.swift",
                "old": $0.old, "new": $0.new, "filter": $0.filter,
            ]
        }
        try JSONEncoder().encode(spec).write(
            to: repo.appendingPathComponent("spec.json")
        )
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let calls = repo.appendingPathComponent("calls")
        let run = try spawn(
            "/usr/bin/env",
            ["python3", harness.script.path, "spec.json", "--switched"],
            environment: harness.childEnvironment([
                "PATH": repo.path + "/bin:" + path, "CALLS": calls.path,
                "TMPDIR": repo.path + "/tmp",
            ]),
            currentDirectory: repo
        )
        let lines = try String(contentsOf: calls, encoding: .utf8)
            .split(separator: "\n")
        return (run, lines.count { !$0.contains("--skip-build") })
    }

    /// Statements for an expression and back, a function inside another,
    /// two rows on one function: all from the one build.
    @Test("rows of every shape run from one build")
    func oneBuildProvesTheList() throws {
        let repo = try makeRepo()
        let (run, builds) = try prove(
            repo,
            [
                ("value", "SizeTests", "1 + 0", "2"),
                ("body", "SizeTests", "1 + 0", "let two = 2\nreturn two"),
                ("inner", "NameTests", "\"b\"", "\"c\""),
                ("outer", "NameTests", "first + last()", "last()"),
                ("inert", "SizeTests", "1 + 0", "0 + 1"),
                ("getter", "SmallTests", "size() < 5", "size() > 5"),
            ]
        )
        #expect(
            run.stdout == """
                value   red
                body    red
                inner   red
                outer   red
                inert   GREEN
                getter  red

                """,
            "\(run.stderr)"
        )
        #expect(builds == 1, "\(run.stderr)")
    }

    /// Each falls back for its own reason, named, and the others keep
    /// their verdict.
    @Test("a row that cannot be switched is built on its own")
    func theRestIsRebuilt() throws {
        let repo = try makeRepo()
        let (run, _) = try prove(
            repo,
            [
                ("value", "SizeTests", "1 + 0", "2"),
                ("stored", "LimitTests", "limit = 3", "limit = 4"),
                ("broken", "SmallTests", "size() < 5", "size() < \"5\""),
                ("beside", "SmallTests", "size() < 5", "size() > 5"),
                ("unread", "IdleTests", "{ 9", "{ 8"),
                ("scanned", "ScanTests", " 9 ", " 7 "),
            ]
        )
        #expect(
            run.stdout == """
                value    red
                stored   red
                broken   BUILD-BROKE
                beside   red
                unread   GREEN
                scanned  red

                """,
            "\(run.stderr)"
        )
        for told in [
            "outside a function body: stored",
            "it does not compile beside the original: broken",
            "never ran the mutated code: scanned",
        ] {
            #expect(run.stderr.contains(told), "\(told): \(run.stderr)")
        }
        #expect(!run.stderr.contains(": beside\n"), "\(run.stderr)")
    }

    /// Its tests never ran the code, so only a build of its own can
    /// say the guard is inert.
    @Test("a GREEN whose code never ran is built")
    func unreachedGreenIsRebuilt() throws {
        let repo = try makeRepo()
        let (run, builds) = try prove(
            repo,
            [("unread", "IdleTests", " 9 ", " 8 ")]
        )
        #expect(run.stdout == "unread  GREEN\n", "\(run.stderr)")
        #expect(run.stderr.contains("its code never ran: unread"))
        #expect(builds == 2)
    }

    @Test("the tree is only read, and every copy is deleted")
    func leavesNothingBehind() throws {
        let repo = try makeRepo()
        let source = repo.appendingPathComponent("Sources/App/Rule.swift")
        let before = try FileManager.default.attributesOfItem(
            atPath: source.path
        )
        // What a killed run leaves: no process has this id.
        try desk.write("", "tmp/kiwidesk-mutate-99999999-a/tree/x", repo)
        _ = try prove(repo, [("value", "SizeTests", "1 + 0", "2")])
        let after = try FileManager.default.attributesOfItem(
            atPath: source.path
        )
        #expect(
            before[.modificationDate] as? Date
                == after[.modificationDate] as? Date
        )
        let left = try FileManager.default.contentsOfDirectory(
            atPath: repo.path + "/tmp"
        )
        #expect(left.filter { $0.hasPrefix("kiwidesk-mutate") } == [])
        let trees = try spawn(
            "/usr/bin/git",
            ["worktree", "list"],
            currentDirectory: repo
        )
        #expect(trees.stdout.split(separator: "\n").count == 1)
    }
}

import Foundation

/// The throwaway package `ExecTestsMutateSwitched` proves in. Its
/// `swift` really compiles the package, so a switch that does not
/// compile, or picks the wrong body, shows.
struct MutateSwitchDesk {
    typealias Row = (name: String, filter: String, old: String, new: String)

    let harness = MutateScriptTests()
    private let desk = MutateScopeDesk()

    /// The harness's temp dir in a case, below its repo.
    static let temp = "scratch"
    static let source = "Sources/App/Rule.swift"

    /// In a module no test target imports, so no build here sees it.
    private static let side = "Sources/Side/Side.swift"
    private static let aside = "func aside() -> Int { 6 }\n"

    private static let rule = """
        nonisolated(unsafe) var log = ""
        struct Rule {
            let limit = 3
            func size() -> Int {
                1 + 0
            }
            func name() -> String {
                let first = "a"
                func last(_ ä: Int = 0) -> String { "b" }
                return first + last()
            }
            var isSmall: Bool { size() < 5 }
            func idle() -> Int { 9 }
            func steps() -> Void {
                #if LOUD
                log += "x"
                #endif
                log += "y"
            }
            func mark() { log += "z" }
            func shape() -> some Equatable { 1 + 1 }
        }
        struct Seed {
            var seed: Int?
            init() { seed = 4 }
        }

        """

    private static let main = """
        let rule = Rule()
        rule.steps()
        rule.mark()
        print("size=\\(rule.size()) name=\\(rule.name()) log=\\(log)")
        print("small=\\(rule.isSmall) limit=\\(rule.limit)")
        print("shape=\\(rule.shape()) seed=\\(Seed().seed ?? 0)")

        """

    /// Each suite checks one line of the program's output. `ScanTests`
    /// and `SideTests` read a source, `QuietTests` fails beside any
    /// switch, `MindTests` where its variable is set, `FragileTests`
    /// dies with one on, `StuckTests` fails from then on until a
    /// build, `BadTests` always, and no suite runs `idle()`.
    private static let swift = """
        #!/bin/sh
        echo "$*" >> "$CALLS"
        verb="$1" built=1
        while [ $# -gt 0 ]; do
            case "$1" in
                --filter) suite="$2" ;;
                --skip-build) built=0 ;;
            esac
            shift
        done
        if [ "$built" = 1 ]; then
            rm -f stuck
            if grep -q KiwiDeskMutant \(source); then
                case "$FAULT" in
                    hang) echo $$ > "$CALLS.pid"; exec sleep 900 ;;
                    silent) echo "error: Build failed"; exit 1 ;;
                    no-slot) exit 75 ;;
                esac
            elif [ "$FAULT" = late-no-slot ]; then
                exit 75
            fi
            swiftc -swift-version 6 -D LOUD -o binary \\
                "$PWD"/Sources/App/*.swift || exit 1
        fi
        [ "$verb" = build ] && exit 0
        case "$suite" in
            "^$") exit 0 ;;
            SizeTests*|OtherTests) ./binary | grep -q size=1 ;;
            NameTests) ./binary | grep -q name=ab ;;
            LogTests) ./binary | grep -q log=xyz ;;
            SmallTests) ./binary | grep -q small=true ;;
            LimitTests) ./binary | grep -q limit=3 ;;
            ShapeTests) ./binary | grep -q shape=2 ;;
            ScanTests) grep -q "{ 9 }" \(source) ;;
            SideTests) grep -q "{ 6 }" \(side) ;;
            SeedTests) ./binary | grep -q seed=4 ;;
            BadTests) false ;;
            MindTests)
                [ -z "$KIWIDESK_MUTANT" ] && ./binary | grep -q size=1 ;;
            StuckTests)
                [ "${KIWIDESK_MUTANT:-0}" = 0 ] || touch stuck
                [ ! -e stuck ] && ./binary | grep -q size=1 ;;
            QuietTests) ! grep -q KIWIDESK_MUTANT binary ;;
            FragileTests)
                [ "${KIWIDESK_MUTANT:-0}" = 0 ] || exit 1
                ./binary | grep -q size=1 ;;
        esac && word=passed || word=failed
        echo "Test run with 1 test in 1 suite $word after 0.1 seconds."
        [ "$word" = passed ]
        """

    func makeRepo() throws -> URL {
        let repo = testTemporaryDirectory.appendingPathComponent(
            "mutate-switched-\(UUID().uuidString)"
        )
        let gate = "#!/bin/sh\nexec \"$@\"\n"
        try write(Self.rule, Self.source, repo)
        try write(Self.main, "Sources/App/main.swift", repo)
        try write(Self.aside, Self.side, repo)
        try write(gate, "scripts/gate-lock", repo)
        try write(Self.swift, "bin/swift", repo)
        let suites = [
            "Size", "Name", "Log", "Small", "Limit", "Shape", "Scan",
            "Quiet", "Fragile", "Idle", "Side", "Seed", "Bad", "Mind",
            "Stuck",
        ]
        try write(
            "import App\n"
                + suites.map { "struct \($0)Tests {}\n" }.joined(),
            "Tests/AppTests/All.swift",
            repo
        )
        try write("struct OtherTests {}\n", "Tests/Two/O.swift", repo)
        try FileManager.default.createDirectory(
            at: repo.appendingPathComponent(Self.temp),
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

    func write(_ text: String, _ path: String, _ repo: URL) throws {
        try desk.write(text, path, repo)
    }

    func writeSpec(_ rows: [Row], _ repo: URL) throws {
        let spec = rows.map {
            [
                "name": $0.name, "old": $0.old, "new": $0.new,
                "file": Self.aside.contains($0.old)
                    ? Self.side : Self.source,
                "filter": $0.filter,
            ]
        }
        try JSONEncoder().encode(spec).write(
            to: repo.appendingPathComponent("spec.json")
        )
    }

    /// The first mutant is on in the caller, as where a list proves
    /// this harness itself.
    func environment(_ repo: URL, _ fault: String) -> [String: String] {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        return harness.childEnvironment([
            "PATH": repo.path + "/bin:" + path, "FAULT": fault,
            "CALLS": repo.path + "/calls",
            "TMPDIR": repo.path + "/" + Self.temp,
            "KIWIDESK_MUTANT": "1",
        ])
    }

    /// The run, and how many times it built.
    func prove(
        _ repo: URL,
        _ rows: [Row],
        _ more: [String] = [],
        fault: String = ""
    ) throws -> (run: ScriptRun, builds: Int) {
        try writeSpec(rows, repo)
        let run = try spawn(
            "/usr/bin/env",
            // `spawn` pins the child's own TMPDIR to the run's root.
            [
                "TMPDIR=\(repo.path)/\(Self.temp)", "python3",
                harness.script.path, "spec.json", "--switched",
            ] + more,
            environment: environment(repo, fault),
            currentDirectory: repo
        )
        let calls = repo.appendingPathComponent("calls")
        let lines = (try? String(contentsOf: calls, encoding: .utf8)) ?? ""
        return (
            run,
            lines.split(separator: "\n")
                .count { !$0.contains("--skip-build") }
        )
    }

    func addTree(_ arguments: [String], _ repo: URL) throws {
        try spawn(
            "/usr/bin/git",
            ["worktree", "add", "-q"] + arguments,
            currentDirectory: repo
        )
    }

    /// What a run leaves in its temp dir and in git's list of trees.
    func copies(_ repo: URL) throws -> [String] {
        let folders = try FileManager.default.contentsOfDirectory(
            atPath: repo.path + "/" + Self.temp
        )
        let trees = try spawn(
            "/usr/bin/git",
            ["worktree", "list"],
            currentDirectory: repo
        )
        return folders.filter { $0.hasPrefix("kiwidesk-mutate") }
            + trees.stdout.split(separator: "\n").dropFirst()
            .map(String.init)
    }
}

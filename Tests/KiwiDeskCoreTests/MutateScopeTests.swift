import Foundation
import Testing

/// What `scripts/mutate` builds for a proof (#4492): nothing where
/// the tests cannot run the mutated code, and one test target where
/// the filter names one. Each test runs the real script in a throwaway
/// package whose `swift` keeps a "binary", a copy of the source that
/// only a run without `--skip-build` renews.
@Suite("Mutation harness builds what a proof needs")
struct MutateScopeTests {
    private let harness = MutateScriptTests()

    /// `ScanTests` reads the source, `BehaviourTests` runs the binary,
    /// `ParityTests` compares the two, and `ViaHelperTests` reaches
    /// the binary through a helper file.
    private static let suites = [
        "ScanTests": ("import Testing", "int scan;"),
        "BehaviourTests": ("@testable import App", "int behaviour;"),
        "ParityTests": ("@testable import App", "int parity;"),
        "ViaHelperTests": (
            "import Testing",
            "extern int helper; int *via(void) { return &helper; }"
        ),
        "Helper": ("import App", "int helper;"),
    ]

    private static let source = "Sources/App/Rule.swift"

    /// The stand-in `swift`: `calls` takes one line a run, and the
    /// verdict is the suite's own check.
    private static let swift = """
        #!/bin/sh
        echo "$*" >> calls
        built=1
        while [ $# -gt 0 ]; do
            case "$1" in
                --filter) suite="$2" ;;
                --skip-build) built=0 ;;
                --event-stream-output-path) events="$2" ;;
            esac
            shift
        done
        [ "$built" = 1 ] && cp \(source) binary
        if [ -n "$events" ] && [ ! -e silent ]; then
            printf '{"kind":"test","payload":{"sourceLocation":' > "$events"
            printf '{"fileID":"AppTests/%s.swift"}}}\\n' "$suite" >> "$events"
        fi
        case "$suite" in
            ScanTests) grep -q alpha \(source) && grep -q alpha notes.txt ;;
            ParityTests) cmp -s \(source) binary ;;
            *) grep -q alpha binary ;;
        esac && word=passed || word=failed
        echo "Test run with 1 test in 1 suite $word after 0.1 seconds."
        [ "$word" = passed ]
        """

    private func write(_ text: String, _ path: String, _ repo: URL) throws {
        let file = repo.appendingPathComponent(path)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try text.write(to: file, atomically: true, encoding: .utf8)
        if text.hasPrefix("#!") {
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: file.path
            )
        }
    }

    private func makeRepo() throws -> URL {
        let repo = testTemporaryDirectory.appendingPathComponent(
            "mutate-scope-\(UUID().uuidString)"
        )
        let objects =
            ".build/out/Intermediates.noindex/P.build/Debug/"
            + "AppTests-p.build/Objects-normal/arm64/"
        try write("let rule = \"alpha\"\n", Self.source, repo)
        try write("alpha\n", "notes.txt", repo)
        try write("#!/bin/sh\nexec \"$@\"\n", "scripts/gate-lock", repo)
        try write(Self.swift, "bin/swift", repo)
        try write("struct OtherTests {}\n", "Tests/Two/O.swift", repo)
        for (name, (imports, code)) in Self.suites {
            try write(
                "\(imports)\nstruct \(name) {}\n",
                "Tests/AppTests/\(name).swift",
                repo
            )
            try write(code, objects + name + ".c", repo)
        }
        let clang = try spawn(
            "/usr/bin/clang",
            ["-c"] + Self.suites.keys.map { $0 + ".c" },
            currentDirectory: repo.appendingPathComponent(objects)
        )
        try #require(clang.status == 0, "\(clang.stderr)")
        for args in [
            ["init", "-q"], ["add", "Sources", "Tests", "notes.txt"],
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
        _ rows: [(filter: String, file: String, new: String)],
        _ more: [String] = []
    ) throws -> (run: ScriptRun, calls: [String]) {
        let spec = rows.map {
            [
                "name": $0.filter, "file": $0.file, "old": "alpha",
                "new": $0.new, "filter": $0.filter,
            ]
        }
        try JSONEncoder().encode(spec).write(
            to: repo.appendingPathComponent("spec.json")
        )
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let run = try spawn(
            "/usr/bin/env",
            ["python3", harness.script.path, "spec.json"] + more,
            environment: harness.childEnvironment([
                "PATH": repo.path + "/bin:" + path
            ]),
            currentDirectory: repo
        )
        let calls = try String(
            contentsOf: repo.appendingPathComponent("calls"),
            encoding: .utf8
        )
        return (run, calls.split(separator: "\n").map(String.init))
    }

    /// The parity row is the trap: without a rebuild it reds on a
    /// mutation it cannot see.
    @Test(
        "a verdict needs a build only where the tests run the code",
        arguments: [
            ("ScanTests", source, "red", false),
            ("BehaviourTests", source, "red", true),
            ("ParityTests", source, "GREEN", true),
            ("ViaHelperTests", source, "red", true),
            ("ScanTests", "notes.txt", "red", false),
            ("BehaviourTests", "notes.txt", "GREEN", false),
            ("ScanTests", "Tests/AppTests/ScanTests.swift", "GREEN", true),
            ("ScanTests", "Tests/AppTests/Helper.swift", "GREEN", false),
        ]
    )
    func buildsWhereNeeded(
        _ suite: String,
        _ file: String,
        _ verdict: String,
        _ builds: Bool
    ) throws {
        let repo = try makeRepo()
        if file.hasPrefix("Tests/") {
            // A suite of its own to mutate, green either way.
            let path = repo.appendingPathComponent(file)
            let text = try String(contentsOf: path, encoding: .utf8)
            try write(text + "// alpha\n", file, repo)
            try spawn(
                "/usr/bin/git",
                [
                    "-c", "user.name=t", "-c", "user.email=t@t",
                    "commit", "-qam", "text",
                ],
                currentDirectory: repo
            )
        }
        let (run, calls) = try prove(repo, [(suite, file, "beta")])
        #expect(run.stdout == "\(suite)  \(verdict)\n", "\(run.stderr)")
        try #require(calls.count == 2, "\(calls)")
        #expect(!calls[0].contains("--skip-build"))
        #expect(calls[1].contains("--skip-build") != builds)
        #expect(calls.allSatisfy { $0.contains("--test-product AppTests") })
    }

    /// A rebuilt mutation leaves its code in the binary, so the runs
    /// that skip the build go first, whatever the spec's order.
    @Test("a run without a build never meets another mutation's binary")
    func readsBeforeBuilds() throws {
        let repo = try makeRepo()
        let (run, calls) = try prove(
            repo,
            [
                ("BehaviourTests", Self.source, "beta"),
                ("ScanTests", Self.source, "beta"),
            ]
        )
        #expect(run.stdout == "BehaviourTests  red\nScanTests       red\n")
        #expect(
            calls.map { $0.contains("--skip-build") }
                == [false, false, true, false]
        )
        #expect(run.stderr.contains("not type-checked: ScanTests\n"))
    }

    @Test(
        "a doubt builds",
        arguments: ["--rebuild", "--no-baseline", "silent"]
    )
    func doubtBuilds(_ doubt: String) throws {
        let repo = try makeRepo()
        let flag = doubt.hasPrefix("--")
        if !flag { try write("", doubt, repo) }
        let (run, calls) = try prove(
            repo,
            [("ScanTests", Self.source, "beta")],
            flag ? [doubt] : []
        )
        #expect(run.stdout == "ScanTests  red\n", "\(run.stderr)")
        #expect(!calls.contains { $0.contains("--skip-build") })
    }

    @Test("a mutation that does not parse proves nothing")
    func brokenTextIsNoProof() throws {
        let repo = try makeRepo()
        let (run, _) = try prove(repo, [("ScanTests", Self.source, "\"(")])
        #expect(run.stdout == "ScanTests  BUILD-BROKE\n", "\(run.stderr)")
        #expect(run.status == 1)
    }

    /// The old time on a file a build saw mutated would tell the next
    /// build that its mutated object is current.
    @Test(
        "only a file no build saw gets its time back",
        arguments: [("ScanTests", true), ("BehaviourTests", false)]
    )
    func fileTime(_ suite: String, _ kept: Bool) throws {
        let repo = try makeRepo()
        let path = repo.appendingPathComponent(Self.source).path
        let old = Date(timeIntervalSince1970: 1_000_000)
        try FileManager.default.setAttributes(
            [.modificationDate: old],
            ofItemAtPath: path
        )
        _ = try prove(repo, [(suite, Self.source, "beta")])
        let now = try FileManager.default.attributesOfItem(atPath: path)
        #expect((now[.modificationDate] as? Date == old) == kept)
    }

    @Test("a filter that may match two targets names neither")
    func sharedFilterNamesNoTarget() throws {
        let repo = try makeRepo()
        let (_, calls) = try prove(
            repo,
            [("ScanTests|OtherTests", Self.source, "beta")]
        )
        #expect(!calls.isEmpty)
        #expect(!calls.contains { $0.contains("--test-product") })
        #expect(!calls.contains { $0.contains("--skip-build") })
    }
}

import Foundation
import Testing

/// The throwaway package `MutateScopeTests` proves in. Its `swift`
/// keeps a "binary", a copy of the source that only a run without
/// `--skip-build` renews.
struct MutateScopeDesk {
    private let harness = MutateScriptTests()

    /// `ScanTests` reads the source, `BehaviourTests` runs the binary,
    /// `ParityTests` compares the two, and `ViaHelperTests` reaches
    /// the binary through a helper file. `ElseTests` watches a module
    /// that the test target does not import.
    private static let suites = [
        "ScanTests": ("import Testing", "int scan;"),
        "BehaviourTests": ("@testable import App", "int behaviour;"),
        "ParityTests": ("@testable import App", "int parity;"),
        "ViaHelperTests": (
            "import Testing",
            "extern int helper; int *via(void) { return &helper; }"
        ),
        "ElseTests": ("@testable import App", "int other;"),
        "Helper": ("import App", "int helper;"),
    ]

    static let source = "Sources/App/Rule.swift"
    static let elsewhere = "Sources/Other/Else.swift"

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
            ElseTests) grep -q alpha Sources/Other/Else.swift ;;
            ParityTests) cmp -s \(source) binary ;;
            *) grep -q alpha binary ;;
        esac && word=passed || word=failed
        echo "Test run with 1 test in 1 suite $word after 0.1 seconds."
        [ "$word" = passed ]
        """

    func write(_ text: String, _ path: String, _ repo: URL) throws {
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

    func makeRepo() throws -> URL {
        let repo = testTemporaryDirectory.appendingPathComponent(
            "mutate-scope-\(UUID().uuidString)"
        )
        let objects =
            ".build/out/Intermediates.noindex/P.build/Debug/"
            + "AppTests-p.build/Objects-normal/arm64/"
        try write("let rule = \"alpha\"\n", Self.source, repo)
        try write("let other = \"alpha\"\n", Self.elsewhere, repo)
        try write("// alpha\n", "Vendor/CApp/c.c", repo)
        try write("alpha\n", "notes.txt", repo)
        try write("#!/bin/sh\nexec \"$@\"\n", "scripts/gate-lock", repo)
        try write(Self.swift, "bin/swift", repo)
        try write(
            "struct OtherTests { func f(labelled: Int) {} } // alpha\n",
            "Tests/Two/O.swift",
            repo
        )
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
            ["init", "-q"],
            ["add", "Sources", "Tests", "Vendor", "notes.txt"],
            [
                "-c", "user.name=t", "-c", "user.email=t@t",
                "commit", "-qm", "seed",
            ],
        ] {
            try spawn("/usr/bin/git", args, currentDirectory: repo)
        }
        return repo
    }

    func prove(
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
}

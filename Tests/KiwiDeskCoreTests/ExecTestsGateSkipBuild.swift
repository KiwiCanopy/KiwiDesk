import Foundation
import Testing

/// `scripts/gate-lock` runs every `swift` through `scripts/gate-bin`,
/// so a `--skip-build` test run after a failed build refuses instead
/// of testing the previous binaries (#4205). A stub stands in for the
/// real `swift`, both as `KIWIDESK_REAL_SWIFT` and first on `PATH`,
/// so a gate-lock that stops routing through the shim runs the stub
/// straight. Named into the `ExecTests` partition: it holds real
/// child processes.
@Suite("Gate refuses a test run over an unbuilt tree")
struct ExecTestsGateSkipBuild {
    /// The verbs spelled the way the gate scripts spell them, so this
    /// file's own text never names a heavy step to the gate hook.
    static let build = "swift $B"
    static let test = "swift $T"

    @Test("a failed build piped into tail refuses --skip-build")
    func failedBuildRefuses() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let run = try desk.gate(
            "\(Self.build) --build-tests | tail -1; "
                + "\(Self.test) --skip-build",
            buildFails: true
        )
        #expect(run.status != 0)
        #expect(run.stderr.contains("#4205"), "\(run.stderr)")
        #expect(!desk.calls.contains("test --skip-build"))
    }

    @Test("a plain build that fails leaves the marker too")
    func plainBuildFailureRefuses() throws {
        let desk = try Desk()
        defer { desk.remove() }
        _ = try desk.gate(Self.build, buildFails: true)
        let run = try desk.gate("\(Self.test) --skip-build")
        #expect(run.status != 0)
        #expect(!desk.calls.contains("test --skip-build"))
    }

    /// The controls: a good build, a good build whose tests are red,
    /// and a test run that built and passed all still allow it.
    @Test("a tree the last build finished still runs --skip-build")
    func builtTreeRuns() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let built = try desk.gate(
            "\(Self.build) --build-tests && \(Self.test) --skip-build"
        )
        #expect(built.status == 0, "\(built.stderr)")
        let red = try desk.gate(
            "\(Self.test) --skip-build",
            testsFail: true
        )
        #expect(red.status == 1)
        #expect(!red.stderr.contains("#4205"), "\(red.stderr)")
        _ = try desk.gate(Self.build, buildFails: true)
        _ = try desk.gate(Self.test)
        let healed = try desk.gate("\(Self.test) --skip-build")
        #expect(healed.status == 0, "\(healed.stderr)")
        #expect(desk.calls.components(separatedBy: "skip").count == 4)
    }

    @Test("the marker follows the build path a step names")
    func scratchPathIsItsOwn() throws {
        let desk = try Desk()
        defer { desk.remove() }
        _ = try desk.gate(
            "\(Self.build) --scratch-path .build/r --build-tests",
            buildFails: true
        )
        let other = try desk.gate("\(Self.test) --skip-build")
        #expect(other.status == 0, "\(other.stderr)")
        let same = try desk.gate(
            "\(Self.test) --skip-build --scratch-path=.build/r"
        )
        #expect(same.status != 0)
    }
}

/// A package folder, a fixture gate dir and the stub `swift`.
private struct Desk {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("gate-skip-\(UUID().uuidString)")
        let bin = root.appendingPathComponent("bin")
        for dir in [bin, root.appendingPathComponent("gate")] {
            try FileManager.default.createDirectory(
                at: dir,
                withIntermediateDirectories: true
            )
        }
        let stub = bin.appendingPathComponent("swift")
        try """
        #!/bin/sh
        echo "$*" >> "$STUB_LOG"
        [ "$1" = build ] && exit "$STUB_BUILD"
        exit "$STUB_TEST"
        """.write(to: stub, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: stub.path
        )
    }

    var calls: String {
        let log = root.appendingPathComponent("calls")
        return (try? String(contentsOf: log, encoding: .utf8)) ?? ""
    }

    func gate(
        _ command: String,
        buildFails: Bool = false,
        testsFail: Bool = false
    ) throws -> ScriptRun {
        var env = ProcessInfo.processInfo.environment
        let bin = root.appendingPathComponent("bin").path
        let path = (env["PATH"] ?? "/usr/bin:/bin")
            .split(separator: ":")
            .filter { !$0.hasSuffix("/scripts/gate-bin") }
        env["PATH"] = ([bin] + path).joined(separator: ":")
        env["KIWIDESK_REAL_SWIFT"] = bin + "/swift"
        env["KIWIDESK_GATE_LOCK_HELD"] = nil
        env["KIWIDESK_GATE_WAIT"] = nil
        env["KIWIDESK_GATE_PRUNE_BELOW_GB"] = "0"
        env["KIWIDESK_GATE_DIR"] =
            root.appendingPathComponent("gate").path
        env["STUB_LOG"] = root.appendingPathComponent("calls").path
        env["STUB_BUILD"] = buildFails ? "1" : "0"
        env["STUB_TEST"] = testsFail ? "1" : "0"
        env["B"] = "build"
        env["T"] = "test"
        return try spawn(
            "/bin/bash",
            [
                scriptFixtureRepoRoot()
                    .appendingPathComponent("scripts/gate-lock").path,
                "bash", "-c", command,
            ],
            environment: env,
            currentDirectory: root
        )
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }
}

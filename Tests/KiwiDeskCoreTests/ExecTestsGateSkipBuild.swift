import Foundation
import Testing

/// `scripts/gate-lock` runs every `swift` through `scripts/gate-bin`,
/// so a `--skip-build` test run over unbuilt test binaries refuses
/// instead of testing the previous ones (#4205). A stub `swift` sits
/// first on `PATH`, so a gate-lock that stops routing through the
/// shim runs the stub straight. Named into the `ExecTests`
/// partition: it holds real child processes.
@Suite("Gate refuses a test run over unbuilt tests")
struct ExecTestsGateSkipBuild {
    @Test("a failed build piped into tail refuses --skip-build")
    func failedBuildRefuses() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let run = try desk.gate(
            "swift build --build-tests | tail -1; "
                + "swift test --skip-build",
            buildFails: true
        )
        #expect(run.status == 78, "\(run.stderr)")
        #expect(run.stderr.contains("#4205"), "\(run.stderr)")
        #expect(!desk.calls.contains("test --skip-build"))
    }

    /// The pin a killed build leaves: written before the build runs.
    @Test("a build of the tests is marked while it runs")
    func buildIsMarkedWhileItRuns() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let run = try desk.gate("swift build --build-tests")
        #expect(run.status == 0, "\(run.stderr)")
        #expect(desk.calls.contains("marked"), "\(desk.calls)")
    }

    @Test("a build without the tests leaves them unbuilt")
    func plainBuildRefuses() throws {
        for fails in [false, true] {
            let desk = try Desk()
            defer { desk.remove() }
            _ = try desk.gate("swift build", buildFails: fails)
            let run = try desk.gate("swift test --skip-build")
            #expect(run.status == 78, "fails: \(fails)")
            #expect(!desk.calls.contains("test --skip-build"))
        }
    }

    @Test("a nested gate-lock routes through the shim too")
    func nestedGateRefuses() throws {
        let desk = try Desk()
        defer { desk.remove() }
        _ = try desk.gate("swift build", nested: true)
        let run = try desk.gate("swift test --skip-build", nested: true)
        #expect(run.status == 78, "\(run.stderr)")
    }

    /// Another tree's shim on PATH is taken out before the real
    /// swift is looked up, so nested trees never chain shims.
    @Test("another tree's shim on PATH never answers")
    func foreignShimIsSkipped() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let run = try desk.gate("swift build --build-tests", foreign: true)
        #expect(run.status == 0, "\(run.stderr)")
        #expect(!desk.calls.contains("foreign"), "\(desk.calls)")
        #expect(desk.calls.contains("build --build-tests"))
    }

    @Test("a call that builds nothing leaves the marker alone")
    func binPathPassesThrough() throws {
        let desk = try Desk()
        defer { desk.remove() }
        _ = try desk.gate("swift build --build-tests --show-bin-path")
        let run = try desk.gate("swift test --skip-build")
        #expect(run.status == 0, "\(run.stderr)")
        _ = try desk.gate("swift build", buildFails: true)
        _ = try desk.gate("swift build --build-tests --show-bin-path")
        let still = try desk.gate("swift test --skip-build")
        #expect(still.status == 78, "\(still.stderr)")
    }

    /// The controls: a good build, a good build whose tests are red,
    /// and a test run that built and passed all still allow it.
    @Test("a tree the last build finished still runs --skip-build")
    func builtTreeRuns() throws {
        let desk = try Desk()
        defer { desk.remove() }
        let built = try desk.gate(
            "swift build --build-tests && swift test --skip-build"
        )
        #expect(built.status == 0, "\(built.stderr)")
        let red = try desk.gate("swift test --skip-build", testsFail: true)
        #expect(red.status == 1, "\(red.stderr)")
        _ = try desk.gate("swift build")
        _ = try desk.gate("swift test")
        let healed = try desk.gate("swift test --skip-build")
        #expect(healed.status == 0, "\(healed.stderr)")
        let skips = desk.calls.components(separatedBy: "--skip-build")
        #expect(skips.count == 4, "\(desk.calls)")
    }

    /// The run built one test target; the other keeps its old binary.
    @Test("a run of one test target leaves the others unbuilt")
    func narrowedRunClearsItsTargetAlone() throws {
        let desk = try Desk()
        defer { desk.remove() }
        _ = try desk.gate("swift build")
        for name in ["A", "B"] {
            let skip = "swift test --skip-build --test-product=\(name)"
            #expect(try desk.gate(skip).status == 78)
            _ = try desk.gate("swift test --test-product \(name)")
            #expect(try desk.gate(skip).status == 0)
            #expect(try desk.gate("swift test --skip-build").status == 78)
        }
        _ = try desk.gate("swift test")
        #expect(try desk.gate("swift test --skip-build").status == 0)
    }

    @Test("the marker follows the build path and configuration")
    func markerIsPerBuild() throws {
        let desk = try Desk()
        defer { desk.remove() }
        _ = try desk.gate(
            "swift build --scratch-path .build/r --build-tests",
            buildFails: true
        )
        _ = try desk.gate("swift build -c release", buildFails: true)
        let other = try desk.gate("swift test --skip-build")
        #expect(other.status == 0, "\(other.stderr)")
        let same = try desk.gate(
            "swift test --skip-build --scratch-path=.build/r"
        )
        #expect(same.status == 78, "\(same.stderr)")
        let release = try desk.gate("swift test --skip-build -c release")
        #expect(release.status == 78, "\(release.stderr)")
    }
}

/// A package folder, a fixture gate dir and the stub `swift`, which
/// logs each call and whether a build ran marked.
private struct Desk {
    let root: URL

    init() throws {
        root = testTemporaryDirectory.appendingPathComponent(
            "gate-skip-\(UUID().uuidString)"
        )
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
        if [ "$1" = build ]; then
            ls .build/kiwidesk-tests-unbuilt-* > /dev/null 2>&1 &&
                echo marked >> "$STUB_LOG"
            exit "$STUB_BUILD"
        fi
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
        testsFail: Bool = false,
        nested: Bool = false,
        foreign: Bool = false
    ) throws -> ScriptRun {
        var env = ProcessInfo.processInfo.environment
        let bin = root.appendingPathComponent("bin").path
        let path = (env["PATH"] ?? "/usr/bin:/bin")
            .split(separator: ":")
            .filter { !$0.hasSuffix("/scripts/gate-bin") }
            .map(String.init)
        let other = root.appendingPathComponent("other/scripts/gate-bin")
        if foreign { try writeForeignShim(in: other) }
        let lead = foreign ? [other.path, bin] : [bin]
        env["PATH"] = (lead + path).joined(separator: ":")
        env["KIWIDESK_REAL_SWIFT"] = nil
        env["KIWIDESK_GATE_LOCK_HELD"] = nested ? "1" : nil
        env["KIWIDESK_GATE_WAIT"] = nil
        env["KIWIDESK_GATE_PRUNE_BELOW_GB"] = "0"
        env["KIWIDESK_GATE_DIR"] =
            root.appendingPathComponent("gate").path
        env["STUB_LOG"] = root.appendingPathComponent("calls").path
        env["STUB_BUILD"] = buildFails ? "1" : "0"
        env["STUB_TEST"] = testsFail ? "1" : "0"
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

    /// A shim of another tree that logs `foreign` and fails.
    private func writeForeignShim(in dir: URL) throws {
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true
        )
        let shim = dir.appendingPathComponent("swift")
        try """
        #!/bin/sh
        echo foreign >> "$STUB_LOG"
        exit 1
        """.write(to: shim, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: shim.path
        )
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }
}

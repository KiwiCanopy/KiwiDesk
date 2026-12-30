import Foundation
import Testing

/// `scripts/test-halves` runs a test target as two processes (#4511),
/// so the job is green only where every listed test ended in exactly
/// one of them. The fixture's helper stands in for the toolchain's.
/// Named into the `ExecTests` partition: it holds real child processes.
@Suite("A test target runs as two processes")
struct ExecTestsTestHalves {
    @Test("both halves pass, over every listed test")
    func bothHalvesRun() throws {
        let (run, calls) = try halves()
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        #expect(run.stdout.contains("4 of 4 listed tests ran"))
        for name in ["A-L", "M-Z"] {
            #expect(run.stdout.contains("process \(name) passed: 2 tests, "))
        }
        #expect(run.stdout.contains(" cores\n"))
        // Built by the command it was given, flags and all.
        #expect(
            calls == "test -Xswiftc -x --test-product App --filter ^$\n"
        )
    }

    /// Each fault is the second process's; the first passes.
    @Test(
        "a fault fails the run and names its process",
        arguments: [
            ("fail", "process M-Z failed (1): 2 tests"),
            ("crash", "process M-Z crashed (SIGSEGV): 1 tests"),
            ("crash", "process M-Z had not finished: App.ZedTests/one()"),
            ("hang", "process M-Z still running after 2 s, so stopped"),
            ("hang", "process M-Z had not finished: App.ZedTests/one()"),
            ("neither", "ran in neither process: App.ZedTests/one()"),
            ("both", "ran in both processes: App.AlphaTests/one()"),
            ("extra", "ran and is not listed: App.NewTests/one()"),
        ]
    )
    func faultFailsTheRun(_ fault: String, _ told: String) throws {
        let (run, _) = try halves(fault)
        #expect(run.status == 1, "\(run.stdout)")
        #expect(run.stdout.contains(told), "\(run.stdout)")
        #expect(run.stdout.contains("process A-L passed: "))
    }

    @Test("a build that fails, or an empty list, runs nothing")
    func nothingToRun() throws {
        for fault in ["build", "empty"] {
            let (run, _) = try halves(fault)
            #expect(run.status == 1, "\(fault)")
            #expect(!run.stdout.contains("process A-L"), "\(fault)")
        }
    }

    /// Both workflows, or a tag would test another way than its pull
    /// request did.
    @Test("the GUI target runs through it, in CI and for a release")
    func workflowsUseIt() throws {
        for workflow in ["ci.yml", "release.yml"] {
            let step = try workflowStep(
                "Test (GUI)",
                in: try workflowSource(workflow)
            )
            #expect(
                step.contains("scripts/test-halves swift test"),
                "\(workflow)"
            )
        }
    }

    private static let helper = """
        #!/usr/bin/env python3
        import json, os, re, signal, sys, time
        args, fault = sys.argv, os.environ["FAULT"]
        suites = ["Alpha", "Late", "Mid", "Zed", "ZedExecTests"]
        tests = [f"App.{suite}Tests/one()" for suite in suites]
        if "--list-tests" in args:
            sys.exit(print("" if fault == "empty" else "\\n".join(tests)))
        skips = [args[i + 1] for i, a in enumerate(args) if a == "--skip"]
        second = "--filter" in args
        only = args[args.index("--filter") + 1] if second else ""
        if fault == "both":
            only = ""
        mine = [
            test for test in tests
            if re.search(only, test)
            and not any(re.search(skip, test) for skip in skips)
        ]
        if second and fault == "neither":
            mine.pop()
        if second and fault == "extra":
            mine.append("App.NewTests/one()")
        at = args.index("--event-stream-output-path") + 1
        out = open(args[at], "w")
        def say(record, **payload):
            line = json.dumps({"kind": record, "payload": payload})
            print(line, file=out, flush=True)
        for test in mine:
            where = {"fileID": "App/A.swift", "line": 3}
            place = test + "/A.swift:3:5"
            say("test", kind="function", id=place, sourceLocation=where)
            say("event", kind="testStarted", testID=place)
            if second and "Zed" in test:
                if fault == "crash":
                    print('{"ki', end="", file=out, flush=True)
                    os.kill(os.getpid(), signal.SIGSEGV)
                if fault == "hang":
                    time.sleep(600)
            say("event", kind="testEnded", testID=place)
        sys.exit(second and fault == "fail")

        """

    /// The run, and what `swift` was called with.
    private func halves(
        _ fault: String = ""
    ) throws -> (run: ScriptRun, calls: String) {
        let desk = testTemporaryDirectory.appendingPathComponent(
            "test-halves-\(UUID().uuidString)"
        )
        let tools =
            "dev/Toolchains/XcodeDefault.xctoolchain"
            + "/usr/libexec/swift/pm/swiftpm-testing-helper"
        for (path, text) in [
            (tools, Self.helper),
            ("bin/xcode-select", "#!/bin/sh\necho \"$PWD/dev\"\n"),
            (
                "bin/swift",
                "#!/bin/sh\necho \"$*\" >> calls\n[ \"$FAULT\" != build ]\n"
            ),
        ] {
            let file = desk.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try text.write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: file.path
            )
        }
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let run = try spawn(
            "/usr/bin/env",
            [
                "python3",
                scriptFixtureRepoRoot()
                    .appendingPathComponent("scripts/test-halves").path,
                "swift", "test", "--test-product", "App",
                "--skip", "ExecTests", "-Xswiftc", "-x",
            ],
            environment: MutateScriptTests().childEnvironment([
                "PATH": desk.path + "/bin:" + path, "FAULT": fault,
                // Long enough for a passing half on a busy machine.
                "KIWIDESK_HALVES_LIMIT": fault == "hang" ? "2" : "600",
            ]),
            currentDirectory: desk
        )
        let calls = desk.appendingPathComponent("calls")
        return (run, try String(contentsOf: calls, encoding: .utf8))
    }
}

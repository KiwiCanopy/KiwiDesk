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
        #expect(run.stdout.contains(" s of CPU, largest process "))
        // Built by the command it was given, flags and all.
        #expect(
            calls == "test -Xswiftc -x --test-product App --filter ^$\n"
        )
    }

    /// Each fault is the second process's; the first passes.
    @Test(
        "a fault fails the run and names its process",
        arguments: [
            ("fail", ["M-Z failed (1): 2 tests"]),
            ("crash", ["M-Z crashed (SIGKILL): 1 tests", unfinished]),
            ("early", ["M-Z ended early (0): 1 tests", unfinished]),
            (
                "hang",
                [
                    "M-Z still running after 15 s, so stopped",
                    unfinished, "process M-Z was at: 9 hung() (in App)",
                ]
            ),
            ("neither", ["M-Z ended early (0): 1 tests", unfinished]),
            ("before", ["M-Z ended early (0): 0 tests", unfinished]),
            ("both", ["ran in both processes: App.AlphaTests/one()"]),
            ("extra", ["ran and is not listed: App.NewTests/one()"]),
        ]
    )
    func faultFailsTheRun(_ fault: String, _ told: [String]) throws {
        let (run, _) = try halves(fault)
        #expect(run.status == 1, "\(run.stdout)")
        for line in told {
            #expect(run.stdout.contains(line), "\(run.stdout)")
        }
        #expect(!run.stderr.contains("Traceback"), "\(run.stderr)")
        // Of the stopped thread, only the target's own frames.
        #expect(!run.stdout.contains("(in dyld)"), "\(run.stdout)")
        #expect(run.stdout.contains("process A-L passed: "))
    }

    /// `sample` waits for a password where developer mode is off.
    @Test("a hang without developer mode never asks for a password")
    func hangWithoutDeveloperMode() throws {
        let (run, calls) = try halves("locked")
        #expect(run.status == 1, "\(run.stdout)\(run.stderr)")
        #expect(run.stdout.contains("M-Z still running after 15 s"))
        #expect(!calls.contains("sample"), "\(calls)")
    }

    /// The fixture's build, or its second process, signals the script,
    /// as a cancelled job does, and then outstays it; `stopwriting` also
    /// ignores the signal and writes on into the folder being deleted.
    @Test(
        "a stopped run shows its output and leaves no process",
        arguments: ["stop", "stopwriting", "stopbuild"]
    )
    func stoppedRunLeavesNothing(_ fault: String) throws {
        let (run, calls) = try halves(fault)
        #expect(run.status == 128 + SIGTERM, "\(run.stderr)")
        #expect(run.stdout.contains("last words"), "\(run.stdout)")
        let line = calls.split(separator: "\n").last ?? ""
        let pid = try #require(pid_t(line), "\(calls)")
        // After the check, or it would hide a process left behind.
        defer { kill(pid, SIGKILL) }
        #expect(kill(pid, 0) == -1 && errno == ESRCH)
        let folders = calls.split(separator: "\n").filter {
            $0.hasPrefix("/")
        }
        #expect(folders.count == (fault == "stopbuild" ? 0 : 1), "\(calls)")
        for folder in folders {
            #expect(!FileManager.default.fileExists(atPath: String(folder)))
        }
    }

    /// Two tests of one name are listed with their place in the file,
    /// a name may hold a line separator, and a test may print bytes
    /// that are no text.
    @Test("names and output of any shape are read")
    func oddNamesAreRead() throws {
        let (run, _) = try halves("odd")
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        #expect(run.stdout.contains("7 of 7 listed tests ran"))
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

    private static let unfinished =
        "process M-Z had not finished: App.ZedTests/one()"

    private static let helper = """
        #!/usr/bin/env python3
        import json, os, re, signal, sys, time
        args, fault = sys.argv, os.environ["FAULT"]
        suites = ["Alpha", "Late", "Mid", "Zed", "ZedExecTests"]
        tests = [f"App.{suite}Tests/one()" for suite in suites]
        if fault == "odd":
            tests += ["App.OddTests/\\u2028()"]
            tests += [f"App.OddTests/two()/A.swift:{n}:5" for n in (3, 4)]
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
            event = {"kind": record, "payload": payload}
            line = json.dumps(event, ensure_ascii=False)
            print(line, file=out, flush=True)
        if second and fault == "before":
            sys.exit()
        for test in mine:
            line = 4 if "A.swift:4" in test else 3
            where = {"fileID": "App/A.swift", "line": line}
            place = test if "A.swift" in test else test + "/A.swift:3:5"
            say("test", kind="function", id=place, sourceLocation=where)
            say("event", kind="testStarted", testID=place)
            if second and "Zed" in test:
                if fault == "crash":
                    print('{"ki', end="", file=out, flush=True)
                    # A signal macOS writes no crash report for (#4549).
                    os.kill(os.getpid(), signal.SIGKILL)
                if fault in ("stop", "stopwriting"):
                    print("last words", flush=True)
                    folder = os.path.dirname(args[at])
                    with open("calls", "a") as calls:
                        print(folder, os.getpid(), sep="\\n", file=calls)
                    if fault == "stopwriting":
                        signal.signal(signal.SIGTERM, signal.SIG_IGN)
                    os.kill(os.getppid(), signal.SIGTERM)
                n, end = 0, time.monotonic() + 60
                while fault == "stopwriting" and time.monotonic() < end:
                    n += 1
                    open(f"{folder}/{n % 5000}", "w").close()
                if fault == "early":
                    os._exit(0)
                if fault in ("hang", "locked", "stop"):
                    time.sleep(60)
            say("event", kind="testEnded", testID=place)
        if second and fault == "odd":
            os.write(1, bytes([255, 254, 10]))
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
            (
                "bin/DevToolsSecurity",
                "#!/bin/sh\n[ $FAULT = locked ] || echo enabled\n"
            ),
            (
                "bin/sample",
                """
                #!/bin/sh
                echo sample >> calls
                printf 'Call graph:\\n9 Thread_1\\n9 start (in dyld)\\n'
                printf '9 hung() (in App)\\n9 Thread_2\\n9 no() (in App)\\n'

                """
            ),
            ("bin/xcode-select", "#!/bin/sh\necho \"$PWD/dev\"\n"),
            (
                "bin/swift",
                """
                #!/bin/sh
                [ "$1" = build ] && exec echo "$PWD/products"
                echo "$*" >> calls
                if [ "$FAULT" = stopbuild ]; then
                    echo "last words"; echo $$ >> calls
                    sleep 1; kill -TERM $PPID; exec sleep 60
                fi
                [ "$FAULT" != build ]

                """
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
            // A script that never ends must not block the suite.
            "/usr/bin/perl",
            [
                "-e", "alarm 120; exec @ARGV", "python3",
                scriptFixtureRepoRoot()
                    .appendingPathComponent("scripts/test-halves").path,
                "swift", "test", "--test-product", "App",
                "--skip", "ExecTests", "-Xswiftc", "-x",
            ],
            environment: MutateScriptTests().childEnvironment([
                "PATH": desk.path + "/bin:" + path, "FAULT": fault,
                // Long enough for a passing half on a busy machine.
                "KIWIDESK_HALVES_LIMIT": ["hang", "locked"].contains(fault)
                    ? "15" : "600",
            ]),
            currentDirectory: desk
        )
        let calls = desk.appendingPathComponent("calls")
        return (run, try String(contentsOf: calls, encoding: .utf8))
    }
}

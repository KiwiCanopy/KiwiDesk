import Foundation

/// A test desk made of stub bundles, for `scripts/test-desk down`
/// (#4029) and `cli` (#4173): each `KiwiDesk.app` runs an ad-hoc
/// signed copy of `cat`, so the script finds and stops it as it
/// would the app. `open`, `defaults` and `osascript` are fakes on
/// `PATH`; no real KiwiDesk, defaults suite or TextEdit is touched.
/// `prev` is the owner's bundle, `mine` the one `up` opened.
struct TestDeskStub {
    let root: URL
    private var bin: URL { root.appendingPathComponent("bin") }

    /// The desk's root as `up` records it: `pwd -P`, so `/private/…`.
    let deskRoot: String

    init() throws {
        let made = testTemporaryDirectory.appendingPathComponent(
            "test-desk-\(UUID().uuidString)"
        )
        let files = FileManager.default
        for name in ["bin", "desk", "home"] {
            try files.createDirectory(
                at: made.appendingPathComponent(name),
                withIntermediateDirectories: true
            )
        }
        // Foundation drops a leading /private; realpath(3) keeps it.
        guard let real = realpath(made.path, nil) else {
            throw CocoaError(.fileNoSuchFile)
        }
        defer { free(real) }
        root = URL(fileURLWithPath: String(cString: real))
        deskRoot = root.appendingPathComponent("desk").path
        for (name, text) in [
            ("open", Self.fakeOpen), ("defaults", "#!/bin/sh\nexit 0\n"),
            ("osascript", "#!/bin/sh\nexit 1\n"),
        ] {
            let tool = bin.appendingPathComponent(name)
            try Data(text.utf8).write(to: tool)
            try files.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: tool.path
            )
        }
        for name in ["prev", "mine", "swapped", "other"] {
            try makeBundle(name)
        }
        try Data(
            "prev=\(bundle("prev").path)\nmine=\(bundle("mine").path)\n"
                .utf8
        ).write(to: URL(fileURLWithPath: deskRoot + "/state"))
    }

    func bundle(_ name: String) -> URL {
        root.appendingPathComponent("\(name)/KiwiDesk.app")
    }

    private func makeBundle(_ name: String) throws {
        let exe = bundle(name).appendingPathComponent(
            "Contents/MacOS/KiwiDesk"
        )
        try FileManager.default.createDirectory(
            at: exe.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try FileManager.default.copyItem(
            at: URL(fileURLWithPath: "/bin/cat"),
            to: exe
        )
        // A copied platform binary is killed at launch unless re-signed.
        let sign = try spawn(
            "/usr/bin/codesign",
            ["-f", "-s", "-", exe.path]
        )
        guard sign.status == 0 else { throw CocoaError(.fileWriteUnknown) }
        // A fresh signature's first launch takes ~0.3 s; paid here, so
        // a stub's own life is what the script sees.
        _ = try spawn("/bin/sh", ["-c", "\"$0\" < /dev/null", exe.path])
    }

    private func environment(_ mode: String) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "\(bin.path):\(env["PATH"] ?? "/usr/bin:/bin")"
        env["HOME"] = root.appendingPathComponent("home").path
        env["STUB_DIR"] = root.path
        env["STUB_OPEN"] = mode
        return env
    }

    /// Starts bundle `name` on `home` through the fake `open`, as a
    /// mid-run swap does; returns its pid.
    func launch(_ name: String, home: String) throws -> pid_t {
        let before = opened.count
        let run = try spawn(
            bin.appendingPathComponent("open").path,
            ["--env", "KIWIDESK_HOME=\(home)", bundle(name).path],
            environment: environment("run")
        )
        guard run.status == 0, opened.count == before + 1 else {
            throw CocoaError(.executableLoad)
        }
        return opened[before]
    }

    /// `scripts/test-desk down` with the fakes first on `PATH`.
    /// `open` is "run", "none" (it returns and starts nothing, as
    /// beside a running instance) or "brief" (the app quits within a second,
    /// as on the machine-wide lock). `exported` is a KIWIDESK_HOME
    /// the calling shell exports.
    func down(open: String = "run", exported: String? = nil) throws
        -> ScriptRun
    {
        try script(["down"], open: open, exported: exported)
    }

    /// `scripts/test-desk cli <args>` on this desk.
    func cli(_ args: [String]) throws -> ScriptRun {
        try script(["cli"] + args, open: "run", exported: nil)
    }

    private func script(
        _ args: [String],
        open: String,
        exported: String?
    ) throws -> ScriptRun {
        // The pointer lives in this stub's own TMPDIR, so suites on
        // other stubs run beside it (#4173).
        let pointer = root.appendingPathComponent("kiwidesk-test-desk.root")
        try Data(deskRoot.utf8).write(to: pointer)
        let script = scriptFixtureRepoRoot()
            .appendingPathComponent("scripts/test-desk").path
        // spawn() pins TMPDIR and clears KIWIDESK_HOME, so the shell
        // exports both.
        let line = """
            export TMPDIR="$1"
            [ -n "$2" ] && export KIWIDESK_HOME="$2"
            shift 2; exec /bin/bash "$@"
            """
        return try spawn(
            "/bin/bash",
            ["-c", line, "desk", root.path + "/", exported ?? "", script]
                + args,
            environment: environment(open)
        )
    }

    /// Makes bundle `name`'s executable fail with status 3.
    func breakBundle(_ name: String) throws {
        let exe = bundle(name).appendingPathComponent(
            "Contents/MacOS/KiwiDesk"
        )
        try FileManager.default.removeItem(at: exe)
        try Data("#!/bin/sh\nexit 3\n".utf8).write(to: exe)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: exe.path
        )
    }

    /// Whether `pid` shows in the process table as a stub bundle.
    func runs(_ pid: pid_t) throws -> Bool {
        try pollBlocking {
            let run = try spawn(
                "/bin/ps",
                ["-o", "command=", "-p", "\(pid)"]
            )
            return run.stdout.contains("KiwiDesk.app/Contents/MacOS")
        }
    }

    /// The pids the fake `open` started, in order.
    var opened: [pid_t] {
        lines("opened").compactMap { pid_t($0) }
    }

    /// The KIWIDESK_HOME each `open` call saw in its environment.
    var openHomes: [String] { lines("homes") }

    private func lines(_ name: String) -> [String] {
        let log = root.appendingPathComponent(name)
        let text = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .dropLast().map(String.init)
    }

    /// Ends every stub this desk started, then its files.
    func remove() {
        // Only a pid still running a stub: a reaped one may be reused.
        for pid in opened {
            let run = try? spawn(
                "/bin/ps",
                ["-o", "command=", "-p", "\(pid)"]
            )
            if run?.stdout.hasPrefix(root.path) == true { kill(pid, SIGKILL) }
        }
        try? FileManager.default.removeItem(at: root)
    }

    /// A stub's life in seconds: past one test's polls and `down`,
    /// short enough that one a dead suite left soon ends.
    private static let stubLife = 120

    /// Stands in for open(1): starts the bundle's executable with its
    /// `--env` pairs. The stub reads a `sleep`, so it ends by itself
    /// should the suite die before `remove()`. A brief one outlives
    /// the script's first look and ends inside its 1 s settle.
    private static let fakeOpen = #"""
        #!/bin/bash
        echo "${KIWIDESK_HOME-}" >> "$STUB_DIR/homes"
        envs=()
        while [ "$#" -gt 1 ]; do
            case "$1" in
            --env) envs+=("$2"); shift 2 ;;
            *) shift ;;
            esac
        done
        life=\#(stubLife)
        case "$STUB_OPEN" in none) exit 0 ;; brief) life=0.6 ;; esac
        sleep "$life" < /dev/null 2> /dev/null \
            | env "${envs[@]}" "$1/Contents/MacOS/KiwiDesk" \
            > /dev/null 2>&1 &
        echo "$!" >> "$STUB_DIR/opened"
        """#
}

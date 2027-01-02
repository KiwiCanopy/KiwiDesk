import Foundation

/// A test desk made of stub bundles, for `scripts/test-desk down`
/// (#4029), `cli` (#4173) and `windows` (#4203): each
/// `KiwiDesk.app` runs an ad-hoc signed copy of `cat`, so the script
/// finds and stops it as it would the app. `open` and `defaults` are
/// fakes on `PATH`, and `swiftc` and `codesign` fail there, so no
/// real KiwiDesk, defaults suite or app is touched and the real
/// subject is never built: `windows` finds `subject(at:reporting:)`'s
/// stub in its place. `prev` is the owner's bundle, `mine` the one
/// `up` opened.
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
            ("swiftc", "#!/bin/sh\nexit 1\n"),
            ("codesign", "#!/bin/sh\nexit 1\n"),
            ("desk-io", Self.fakeIO), ("sleep", Self.fakeSleep),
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
        // Never the real one: it would read and release real keys.
        env["KIWIDESK_DESK_IO"] = bin.appendingPathComponent("desk-io").path
        env["KIWIDESK_DESK_PACE"] = "0"
        return env
    }

    /// Starts bundle `name` on `home` through the fake `open`, as a
    /// mid-run swap does; returns its pid. A `holdsQuit` one ignores
    /// TERM, as a KiwiDesk whose quit was cancelled does.
    func launch(
        _ name: String,
        home: String,
        holdsQuit: Bool = false
    ) throws -> pid_t {
        let before = opened.count
        let run = try spawn(
            bin.appendingPathComponent("open").path,
            ["--env", "KIWIDESK_HOME=\(home)", bundle(name).path],
            environment: environment(holdsQuit ? "held" : "run")
        )
        guard run.status == 0, opened.count == before + 1 else {
            throw CocoaError(.executableLoad)
        }
        return opened[before]
    }

    /// `scripts/test-desk down` with the fakes first on `PATH`.
    /// `open` is "run", "none" (it returns and starts nothing, as
    /// beside a running instance), "brief" (the app quits within a second,
    /// as on the machine-wide lock) or "beside" (bundle `other` starts
    /// right after it). `exported` is a KIWIDESK_HOME
    /// the calling shell exports.
    func down(
        open: String = "run",
        exported: String? = nil,
        more: Bool = false
    ) throws -> ScriptRun {
        try script(
            ["down"] + (more ? ["--more"] : []),
            open: open,
            exported: exported
        )
    }

    /// `scripts/test-desk cli <args>` on this desk.
    func cli(_ args: [String]) throws -> ScriptRun {
        try script(["cli"] + args, open: "run", exported: nil)
    }

    /// `scripts/test-desk windows <count>` on this desk.
    func windows(_ count: Int) throws -> ScriptRun {
        try script(["windows", "\(count)"], open: "run", exported: nil)
    }

    private func script(
        _ args: [String],
        open: String,
        exported: String?
    ) throws -> ScriptRun {
        // The pointer lives in this stub's own scratch folder, so
        // suites on other stubs run beside it (#4173).
        let pointer = root.appendingPathComponent("kiwidesk-test-desk.root")
        try Data(deskRoot.utf8).write(to: pointer)
        let script = scriptFixtureRepoRoot()
            .appendingPathComponent("scripts/test-desk").path
        // spawn() clears KIWIDESK_HOME, so the shell exports it.
        let line = """
            [ -n "$1" ] && export KIWIDESK_HOME="$1"
            shift; cd "$STUB_DIR"; exec /bin/bash "$@"
            """
        return try spawn(
            "/bin/bash",
            ["-c", line, "desk", exported ?? "", script] + args,
            environment: environment(open),
            scratch: root
        )
    }

    /// Makes bundle `name`'s executable fail with status 3.
    func breakBundle(_ name: String) throws {
        try write(bundle(name), "KiwiDesk", "#!/bin/sh\nexit 3\n")
    }

    /// Makes bundle `name`'s CLI answer `get_state` with `ids` as the
    /// windows the desk tracks.
    func tracks(_ name: String, _ ids: [Int]) throws {
        let list = ids.map { "{\"id\": \($0)}" }
            .joined(separator: ", ")
        try write(
            bundle(name),
            "KiwiDesk",
            "#!/bin/sh\necho '{\"windows\": [\(list)]}'\n"
        )
    }

    /// A stub subject at `dir/KDSubject.app`: it writes `ids` to its
    /// `--report` file (no file at all when nil), then lives on under
    /// its own path, as the built subject would. `hold` is the seconds
    /// it stays `/bin/bash <path>` first, where `down` cannot see it.
    @discardableResult
    func subject(
        at dir: URL,
        reporting ids: [Int]?,
        hold: Int = 0
    ) throws -> URL {
        let app = dir.appendingPathComponent("KDSubject.app")
        let lines = (ids ?? []).map { "\($0)\\n" }.joined()
        let report =
            ids == nil
            ? ""
            : "while [ \"$#\" -gt 1 ]; do\n"
                + "  [ \"$1\" = --report ] && printf '\(lines)' > \"$2\"\n"
                + "  shift\ndone\n"
        try write(
            app,
            "KDSubject",
            "#!/bin/bash\n\(report)"
                + (hold > 0 ? "/bin/sleep \(hold)\n" : "")
                + "exec -a \"$0\" /bin/sleep \(Self.stubLife)\n"
        )
        return app
    }

    /// Starts the subject at `app` through the fake `open`, as
    /// `windows` does; returns its pid once the subject runs under its
    /// own path, which `down` finds it by (#4247).
    func launchSubject(_ app: URL) throws -> pid_t {
        let before = opened.count
        let run = try spawn(
            bin.appendingPathComponent("open").path,
            ["-n", "-a", app.path, "--args", "--windows", "1"],
            environment: environment("run")
        )
        guard run.status == 0, opened.count == before + 1 else {
            throw CocoaError(.executableLoad)
        }
        let pid = opened[before]
        let up = try pollBlocking {
            try command(of: pid).hasPrefix(app.path + "/")
        }
        guard up else {
            throw SubjectNeverUnderItsPath(shown: try command(of: pid))
        }
        return pid
    }

    struct SubjectNeverUnderItsPath: Error { let shown: String }

    /// `pid`'s command line in the process table, empty once it ended.
    private func command(of pid: pid_t) throws -> String {
        try spawn("/bin/ps", ["-o", "command=", "-p", "\(pid)"]).stdout
    }

    /// Writes `text` as bundle `app`'s executable `name`.
    private func write(_ app: URL, _ name: String, _ text: String) throws {
        let exe = app.appendingPathComponent("Contents/MacOS/\(name)")
        let files = FileManager.default
        try? files.removeItem(at: exe)
        try files.createDirectory(
            at: exe.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(text.utf8).write(to: exe)
        try files.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: exe.path
        )
    }

    /// Whether `pid` shows in the process table as a stub bundle: by
    /// the line's start, since the fake `open`'s `env` names it too.
    func runs(_ pid: pid_t) throws -> Bool {
        try pollBlocking {
            try command(of: pid).hasPrefix(root.path + "/")
        }
    }

    /// The pids the fake `open` started, in order.
    var opened: [pid_t] {
        lines("opened").compactMap { pid_t($0) }
    }

    /// The earlier ones still running when `open` last ran.
    var runningAtLastOpen: [pid_t] {
        lines("running").compactMap { pid_t($0) }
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
        // Anywhere in the line, for a stub still before its `exec`.
        for pid in opened {
            let shown = try? command(of: pid)
            if shown?.contains(root.path + "/") == true { kill(pid, SIGKILL) }
        }
        try? FileManager.default.removeItem(at: root)
    }

    /// A stub's life in seconds: past one test's polls and `down`,
    /// short enough that one a dead suite left soon ends.
    private static let stubLife = 120

    /// Stands in for open(1): starts the bundle's executable, named
    /// for the bundle, with its `--env` pairs and its `--args`. A stub
    /// reads a `sleep`, so it ends by itself should the suite die
    /// before `remove()`. A brief one outlives the script's first look
    /// and ends inside its 1 s settle.
    private static let fakeOpen = #"""
        #!/bin/bash
        echo "${KIWIDESK_HOME-}" >> "$STUB_DIR/homes"
        : > "$STUB_DIR/running"
        for pid in $(cat "$STUB_DIR/opened" 2> /dev/null); do
            # One killed but not yet reaped still answers `kill -0`.
            case "$(/bin/ps -o command= -p "$pid")" in
            "$STUB_DIR"/*) echo "$pid" >> "$STUB_DIR/running" ;;
            esac
        done
        envs=(); app=""; args=()
        while [ "$#" -gt 0 ]; do
            case "$1" in
            --env) envs+=("$2"); shift 2 ;;
            -a) app="$2"; shift 2 ;;
            --args) shift; args=("$@"); break ;;
            -*) shift ;;
            *) app="$1"; shift ;;
            esac
        done
        exe="$app/Contents/MacOS/$(basename "$app" .app)"
        life=\#(stubLife)
        case "$STUB_OPEN" in
        none) exit 0 ;;
        brief) life=0.6 ;;
        held) trap '' TERM ;; # an ignored signal survives the exec
        esac
        sleep "$life" < /dev/null 2> /dev/null \
            | env "${envs[@]}" "$exe" "${args[@]}" > /dev/null 2>&1 &
        echo "$!" >> "$STUB_DIR/opened"
        if [ "$STUB_OPEN" = beside ]; then
            sleep "$life" < /dev/null 2> /dev/null \
                | "$STUB_DIR/other/KiwiDesk.app/Contents/MacOS/KiwiDesk" \
                    > /dev/null 2>&1 &
            echo "$!" >> "$STUB_DIR/opened"
        fi
        """#
}

import Foundation
import Testing

/// A stopped `scripts/gate-lock` takes its wait and its command with
/// it, and logs how the turn ended (#4143), on `PruneDesk`'s own
/// gate dir. Named into the `ExecTests` partition: it holds real
/// child processes.
@Suite("gate-lock stops with its wait and its command")
struct ExecTestsGateLockStop {
    /// A waiter left behind would run the command later, for nobody,
    /// after its session moved on.
    @Test(
        "a signal in the queue ends the wait, and nothing runs later",
        arguments: [SIGTERM, SIGINT, SIGHUP]
    )
    func signalInQueueEndsTheWait(_ signal: Int32) throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let holder = try desk.hold(
            "/usr/bin/lockf",
            ["-k", desk.lock.path, "/bin/cat"]
        )
        defer { holder.release() }
        try desk.waitUntilGateHeld()
        let gate = try start(desk, "echo ran > ran")
        defer { if gate.isRunning { gate.terminate() } }
        let waiter = try child(of: gate)
        kill(gate.processIdentifier, signal)
        gate.waitUntilExit()
        #expect(diedOf(signal, gate))
        #expect(ends(waiter), "the waiter is still queued")
        holder.release()
        #expect(try desk.gateLock(lowDisk: false).status == 0)
        #expect(!ran(desk), "the command ran after its gate-lock ended")
        let turns = turns(desk)
        try #require(!turns.isEmpty, "nothing logged")
        #expect(turns[0][1] == "cancel", "\(turns)")
        #expect(turns[0][5] == "limit=7200", "\(turns)")
    }

    /// A command left running would hold the slot after the caller
    /// stopped watching, and log no end.
    @Test("a signal mid-run ends the command and logs its release")
    func signalMidRunEndsTheCommand() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let gate = try start(desk, "echo $$ > child; exec sleep 900")
        defer { if gate.isRunning { gate.terminate() } }
        let command = try #require(pid_t(try waitFor(desk, "child")))
        kill(gate.processIdentifier, SIGTERM)
        gate.waitUntilExit()
        #expect(diedOf(SIGTERM, gate))
        #expect(ends(command), "the command outlived its gate-lock")
        #expect(turns(desk).map { $0[1] } == ["acquire", "release"])
    }

    /// A parent outliving its killed step would run the next one with
    /// the slot already free and the lock marked held (#4143).
    @Test("a signal mid-run ends the steps after the running one")
    func signalMidRunEndsTheLaterSteps() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let gate = try start(
            desk,
            "echo $$ > child; sleep 900 | cat; echo ran > ran"
        )
        defer { if gate.isRunning { gate.terminate() } }
        let command = try #require(pid_t(try waitFor(desk, "child")))
        _ = try child(of: command, named: "sleep")
        kill(gate.processIdentifier, SIGTERM)
        gate.waitUntilExit()
        #expect(ends(command), "the command outlived its gate-lock")
        #expect(!ran(desk), "the next step ran after gate-lock ended")
    }

    /// The slot frees when lockf ends: a command still stopping would
    /// run beside the next holder. A signal to gate-lock alone; one
    /// to its whole group, as `terminate()` sends, reaches lockf too.
    @Test("a stopped command has ended before gate-lock returns")
    func stoppedCommandEndsFirst() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let gate = try start(
            desk,
            "trap 'sleep 1; echo done > late; exit 0' TERM; "
                + "echo $$ > child; while :; do sleep 0.1; done"
        )
        defer { if gate.isRunning { gate.terminate() } }
        _ = try waitFor(desk, "child")
        kill(gate.processIdentifier, SIGTERM)
        gate.waitUntilExit()
        let late = desk.repo.appendingPathComponent("late")
        #expect(
            FileManager.default.fileExists(atPath: late.path),
            "gate-lock returned while its command was still stopping"
        )
    }

    /// SIGKILL reaches no trap: the waiter checks for its gate-lock
    /// once it holds the slot, and hands the slot back unused.
    @Test("a waiter whose gate-lock was killed runs nothing")
    func killedGateLockRunsNothing() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let holder = try desk.hold(
            "/usr/bin/lockf",
            ["-k", desk.lock.path, "/bin/cat"]
        )
        defer { holder.release() }
        try desk.waitUntilGateHeld()
        let gate = try start(desk, "echo ran > ran")
        let waiter = try child(of: gate)
        kill(gate.processIdentifier, SIGKILL)
        gate.waitUntilExit()
        holder.release()
        #expect(ends(waiter), "the waiter kept the slot")
        #expect(!ran(desk), "the command ran after its gate-lock died")
        #expect(turns(desk).isEmpty, "\(turns(desk))")
    }

    /// A gate-lock killed mid-run leaves `lockf` and its command
    /// behind; the desk's removal ends them (#4162).
    @Test("removing the desk ends what a killed gate-lock left")
    func removalEndsOrphans() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let gate = try start(
            desk,
            "echo $$ > child; while :; do sleep 0.1; done"
        )
        defer { if gate.isRunning { gate.terminate() } }
        let command = try #require(pid_t(try waitFor(desk, "child")))
        kill(gate.processIdentifier, SIGKILL)
        gate.waitUntilExit()
        desk.remove()
        #expect(ends(command), "the command outlived the desk")
    }

    /// A background command's stdin is /dev/null unless named: the
    /// release script asks its questions there.
    @Test("the gated command keeps its stdin")
    func gatedCommandKeepsStdin() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let input = Pipe()
        let gate = try start(desk, "cat > got", stdin: input)
        defer { if gate.isRunning { gate.terminate() } }
        input.fileHandleForWriting.write(Data("piped\n".utf8))
        try input.fileHandleForWriting.close()
        gate.waitUntilExit()
        #expect(gate.terminationStatus == 0)
        #expect(try waitFor(desk, "got") == "piped")
    }

    /// `gate-lock sh -c <line>` from the desk's repo, with the
    /// environment `spawn` gives a script's child.
    private func start(
        _ desk: PruneDesk,
        _ line: String,
        stdin: Any = FileHandle.nullDevice
    ) throws -> Process {
        var env = scriptChildEnvironment(desk.environment)
        env["KIWIDESK_GATE_PRUNE_BELOW_GB"] = "0"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [
            desk.script("gate-lock").path, "/bin/sh", "-c", line,
        ]
        process.environment = env
        process.currentDirectoryURL = desk.repo
        process.standardInput = stdin
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process
    }

    /// Whether the process died of `signal` rather than exiting: a
    /// shell calling gate-lock stops on it too.
    private func diedOf(_ signal: Int32, _ process: Process) -> Bool {
        process.terminationReason == .uncaughtSignal
            && process.terminationStatus == signal
    }

    /// The gate-lock's waiting `lockf`, never its busy probe
    /// (`lockf -k -s -t 0`), which runs before the traps are set.
    private func child(of gate: Process) throws -> pid_t {
        try child(of: gate.processIdentifier, named: "lockf -k -t")
    }

    /// A child of `parent` whose command line has `name`, once it
    /// has started.
    private func child(of parent: pid_t, named name: String) throws -> pid_t {
        var pid: pid_t?
        let came = try pollBlocking {
            let run = try spawn(
                "/usr/bin/pgrep",
                ["-P", "\(parent)", "-f", name]
            )
            pid = pid_t(
                run.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            return pid != nil
        }
        try #require(came, "\(parent) never started \(name)")
        return try #require(pid)
    }

    /// A killed process takes a moment to be reaped. Kills a
    /// survivor, so no waiter outlives the test.
    private func ends(_ pid: pid_t) -> Bool {
        if pollBlocking({ kill(pid, 0) != 0 }) { return true }
        kill(pid, SIGKILL)
        return false
    }

    private func ran(_ desk: PruneDesk) -> Bool {
        FileManager.default.fileExists(
            atPath: desk.repo.appendingPathComponent("ran").path
        )
    }

    /// The file's text once it has any.
    private func waitFor(_ desk: PruneDesk, _ name: String) throws -> String {
        let file = desk.repo.appendingPathComponent(name)
        var text = ""
        let came = pollBlocking {
            text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            return !text.isEmpty
        }
        try #require(came, "\(name) never came")
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The log's lines, each split into its fields.
    private func turns(_ desk: PruneDesk) -> [[String]] {
        let log = desk.root.appendingPathComponent(
            "gate/kiwidesk-gate.log"
        )
        let text = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map {
            $0.split(separator: " ").map(String.init)
        }
    }
}

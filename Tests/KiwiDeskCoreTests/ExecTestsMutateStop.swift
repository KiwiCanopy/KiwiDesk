import Foundation
import Testing

/// Stopping `scripts/mutate` leaves no process, no slot and no mutated
/// file behind (#4127), on `ExecTestsMutateSlot`'s stand-in gate.
/// Named into the `ExecTests` partition: it holds real child
/// processes.
@Suite("Mutation harness stops cleanly")
struct ExecTestsMutateStop {
    private let harness = MutateScriptTests()
    /// Each spec here lists one mutation: a script that missed its
    /// signal would start the next one's sleeper, and wait it out.
    private let slot = ExecTestsMutateSlot()

    /// Stopped mid-run, the tests end before the slot is free, or
    /// they run on beside the next session's.
    @Test(
        "a signal mid-run ends the tests, then frees the slot",
        arguments: [
            (SIGTERM, "sh -c 'echo $$ > child; exec sleep 900'"),
            // Deaf to SIGINT, and holding no pipe that would tell.
            (
                SIGHUP,
                "sh -c 'trap \"\" INT; echo $$ > child; exec sleep 900' "
                    + "< /dev/null > /dev/null 2>&1 & wait"
            ),
        ]
    )
    func signalMidRunEndsTests(
        _ signal: Int32,
        _ command: String
    ) throws {
        let repo = try slot.makeGatedRepo(rows: 1)
        // The sleeper is a child of the test command, not the command.
        try command.write(
            to: repo.appendingPathComponent("guard.sh"),
            atomically: true,
            encoding: .utf8
        )
        let process = try start(repo)
        defer { if process.isRunning { process.terminate() } }
        let child = try #require(
            pid_t(
                try waitFor(repo, "child")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            )
        )
        #expect(try harness.contents(repo) == "beta\n")
        kill(process.processIdentifier, signal)
        #expect(ends(child), "the test outlived the run")
        process.waitUntilExit()
        #expect(process.terminationStatus == 130)
        #expect(try harness.contents(repo) == "alpha\n")
        let gate = try spawn(
            "/usr/bin/lockf",
            ["-k", "-t", "0", "gate", "/usr/bin/true"],
            currentDirectory: repo
        )
        #expect(gate.status == 0, "the slot is still held")
    }

    /// A waiter left behind would hold the caller's stderr open and
    /// take the slot later, for nobody.
    @Test(
        "a signal in the queue leaves no waiter behind",
        arguments: [false, true]
    )
    func signalInQueueLeavesNoWaiter(_ beforeStart: Bool) throws {
        let repo = try slot.makeGatedRepo(rows: 1)
        let holder = Process()
        holder.executableURL = URL(fileURLWithPath: "/usr/bin/lockf")
        holder.arguments = ["-k", "gate", "/bin/cat"]
        holder.currentDirectoryURL = repo
        let input = Pipe()
        holder.standardInput = input
        holder.standardOutput = FileHandle.nullDevice
        try holder.run()
        defer {
            try? input.fileHandleForWriting.close()
            holder.waitUntilExit()
        }
        let errors = Pipe()
        let process = try start(
            repo,
            // The polls below can take minutes, the clock check not.
            ["KIWIDESK_GATE_WAIT": beforeStart ? "90" : "3000"],
            launcher: beforeStart ? ["-c", Self.signalsItself] : [],
            stderr: errors
        )
        defer { if process.isRunning { process.terminate() } }
        let started = Date()
        if !beforeStart {
            let text = try waitFor(repo, "waiter")
            let waiter = try #require(
                pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
            )
            process.terminate()
            #expect(ends(waiter), "the waiter is still queued")
        }
        _ = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if beforeStart {
            // A waiter left behind holds the stream for all 90 s.
            #expect(Date().timeIntervalSince(started) < 75)
        }
        #expect(process.terminationStatus == 130)
    }

    /// A stop that ran before the new process was recorded would
    /// leave it running, with the slot free.
    @Test("a signal as the tests start still ends them")
    func signalAtStartEndsTests() throws {
        let repo = try slot.makeGatedRepo(rows: 1)
        try "exec sleep 900".write(
            to: repo.appendingPathComponent("guard.sh"),
            atomically: true,
            encoding: .utf8
        )
        // Inside a gate the test command is the first child.
        let process = try start(
            repo,
            ["KIWIDESK_GATE_LOCK_HELD": "1", "SIGNAL_AFTER": "1"],
            launcher: ["-c", Self.signalsItself]
        )
        defer { if process.isRunning { process.terminate() } }
        let child = try #require(
            pid_t(try waitFor(repo, "started"))
        )
        #expect(ends(child), "the test outlived the run")
        process.waitUntilExit()
        #expect(process.terminationStatus == 130)
        #expect(try harness.contents(repo) == "alpha\n")
    }

    /// Runs the script and sends it SIGTERM around its start of a
    /// child: before, since one that inherited an ignored signal would
    /// sit out the queue, or after, when only `Popen` knows the pid.
    private static let signalsItself = """
        import os, runpy, signal, subprocess, sys
        class Popen(subprocess.Popen):
            def __init__(self, *args, **more):
                child = more.get("start_new_session")
                after = "SIGNAL_AFTER" in os.environ
                if child and not after:
                    os.kill(os.getpid(), signal.SIGTERM)
                super().__init__(*args, **more)
                if child and after:
                    with open("started", "w") as file:
                        file.write(str(self.pid))
                    os.kill(os.getpid(), signal.SIGTERM)
        subprocess.Popen = Popen
        sys.argv.pop(0)
        sys.path.insert(0, os.path.dirname(sys.argv[0]))
        runpy.run_path(sys.argv[0], run_name="__main__")
        """

    private func start(
        _ repo: URL,
        _ environment: [String: String] = [:],
        launcher: [String] = [],
        stderr: Any = FileHandle.nullDevice
    ) throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments =
            launcher + [
                harness.script.path, "spec.json", "--no-baseline",
                "--test-cmd", ExecTestsMutateSlot.gated,
            ]
        process.environment = harness.childEnvironment(environment)
        process.currentDirectoryURL = repo
        process.standardOutput = FileHandle.nullDevice
        process.standardError = stderr
        try process.run()
        return process
    }

    /// A killed child takes a moment to be reaped. Kills a survivor,
    /// whose own sleep or wait is far longer than a stretched poll.
    private func ends(_ pid: pid_t) -> Bool {
        if pollBlocking({ kill(pid, 0) != 0 }) { return true }
        kill(pid, SIGKILL)
        return false
    }

    /// The file's text once it has any.
    private func waitFor(_ repo: URL, _ name: String) throws -> String {
        let file = repo.appendingPathComponent(name)
        var text = ""
        let came = pollBlocking {
            text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            return !text.isEmpty
        }
        try #require(came, "\(name) never came")
        return text
    }
}

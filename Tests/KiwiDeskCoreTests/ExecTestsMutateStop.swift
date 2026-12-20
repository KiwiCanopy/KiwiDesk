import Foundation
import Testing

/// Stopping `scripts/mutate` leaves no process, no slot and no mutated
/// file behind (#4127), on `ExecTestsMutateSlot`'s stand-in gate.
/// Named into the `ExecTests` partition: it holds real child
/// processes.
@Suite("Mutation harness stops cleanly")
struct ExecTestsMutateStop {
    private let harness = MutateScriptTests()
    private let slot = ExecTestsMutateSlot()

    /// Stopped mid-run, the tests end before the slot is free, or
    /// they run on beside the next session's.
    @Test(
        "a signal mid-run ends the tests, then frees the slot",
        arguments: [
            (SIGTERM, "sh -c 'echo $$ > child; exec sleep 90'"),
            // Deaf to SIGINT, and holding no pipe that would tell.
            (
                SIGHUP,
                "sh -c 'trap \"\" INT; echo $$ > child; exec sleep 90' "
                    + "< /dev/null > /dev/null 2>&1 & wait"
            ),
        ]
    )
    func signalMidRunEndsTests(
        _ signal: Int32,
        _ command: String
    ) throws {
        let repo = try slot.makeGatedRepo()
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
        process.waitUntilExit()
        #expect(process.terminationStatus == 130)
        #expect(try harness.contents(repo) == "alpha\n")
        #expect(ends(child), "the test outlived the run")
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
        let repo = try slot.makeGatedRepo()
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
            ["KIWIDESK_GATE_WAIT": "90"],
            launcher: beforeStart ? ["-c", Self.signalsItself] : [],
            stderr: errors
        )
        defer { if process.isRunning { process.terminate() } }
        let started = Date()
        var waiter: pid_t?
        if !beforeStart {
            let text = try waitFor(repo, "waiter")
            waiter = pid_t(
                text.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            #expect(waiter != nil)
            process.terminate()
        }
        _ = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        // A waiter left behind holds the stream for all 90 s.
        #expect(Date().timeIntervalSince(started) < 75)
        #expect(process.terminationStatus == 130)
        if let waiter {
            #expect(ends(waiter), "the waiter is still queued")
        }
    }

    /// A stop that ran before the new process was recorded would
    /// leave it running, with the slot free.
    @Test("a signal as the tests start still ends them")
    func signalAtStartEndsTests() throws {
        let repo = try slot.makeGatedRepo()
        try "sleep 90".write(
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
        process.waitUntilExit()
        #expect(process.terminationStatus == 130)
        #expect(try harness.contents(repo) == "alpha\n")
        #expect(ends(child), "the test outlived the run")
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

    /// A killed child takes a moment to be reaped.
    private func ends(_ pid: pid_t) -> Bool {
        let deadline = Date().addingTimeInterval(30)
        while kill(pid, 0) == 0, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }
        return kill(pid, 0) != 0
    }

    /// The file's text once it has any.
    private func waitFor(_ repo: URL, _ name: String) throws -> String {
        let file = repo.appendingPathComponent(name)
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            let text = try? String(contentsOf: file, encoding: .utf8)
            if let text, !text.isEmpty { return text }
            Thread.sleep(forTimeInterval: 0.02)
        }
        return try #require(nil as String?, "\(name) never came")
    }
}

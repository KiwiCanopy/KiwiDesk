import Foundation
import Testing

/// `scripts/gate-lock` runs `scripts/prune-tmpdir` inside its lock
/// on the gated command's `$TMPDIR`, and the script's alarm ends a
/// stall, on `ExecTestsPruneTmpdir`'s fixture temp dir. Named into
/// the `ExecTests` partition: it holds real child processes.
@Suite("gate-lock prunes the temp dir inside its lock")
struct ExecTestsPruneTmpdirGate {
    /// The wiring: a gate run sweeps its command's `$TMPDIR`, and
    /// still runs the command.
    @Test("gate-lock prunes the command's temp dir and runs it")
    func gateLockPrunes() throws {
        let desk = try ExecTestsPruneTmpdir.makeDesk()
        defer { desk.remove() }
        let run = try gateLock(desk)
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout == "gated\n", "\(run.stdout)")
        #expect(!desk.exists("TemporaryDirectory.empty"))
        #expect(!desk.exists("TemporaryDirectory.leftovers"))
        #expect(desk.exists("TemporaryDirectory.otherFile"))
    }

    /// A prune moved ahead of gate-lock's own lockf would run while
    /// another gate step holds the slot.
    @Test("gate-lock never prunes before it holds the gate")
    func gateLockPrunesOnlyInsideTheLock() throws {
        let desk = try ExecTestsPruneTmpdir.makeDesk()
        defer { desk.remove() }
        let holder = Process()
        holder.executableURL = URL(fileURLWithPath: "/usr/bin/lockf")
        holder.arguments = ["-k", desk.lock.path, "/bin/cat"]
        let input = Pipe()
        holder.standardInput = input
        try holder.run()
        defer {
            try? input.fileHandleForWriting.close()
            holder.waitUntilExit()
        }
        let held = try pollBlocking {
            let probe = try spawn(
                "/usr/bin/lockf",
                ["-k", "-t", "0", desk.lock.path, "/usr/bin/true"]
            )
            return probe.status == 75
        }
        #expect(held, "the holder never took the fixture gate")
        let run = try gateLock(desk, wait: "1")
        #expect(run.status == 75, "\(run.stdout)\(run.stderr)")
        #expect(desk.exists("TemporaryDirectory.empty"))
    }

    private func gateLock(
        _ desk: ExecTestsPruneTmpdir.Desk,
        wait: String? = nil
    ) throws -> ScriptRun {
        var env = desk.environment
        env["KIWIDESK_GATE_WAIT"] = wait
        // `spawn` pins the child's TMPDIR to the run's root; `env`
        // re-points it, so the gate's own default path runs.
        return try spawn(
            "/usr/bin/env",
            [
                "TMPDIR=\(desk.temp.path)/", "/bin/bash",
                desk.script("gate-lock"), "echo", "gated",
            ],
            environment: env,
            currentDirectory: desk.root
        )
    }

    /// `getconf` on PATH stalls and no `TMPDIR` is set, so the
    /// script hangs resolving its dir, and only the alarm ends it.
    /// A dry run, since the dir it would resolve is a real one.
    @Test("the timeout alarm ends a stalled sweep")
    func timeoutEndsAStall() throws {
        let desk = try ExecTestsPruneTmpdir.makeDesk()
        defer { desk.remove() }
        let ran = try StallStub.firstThatRan(in: desk.root) {
            stub,
            timeout in
            try stub.install(as: "getconf")
            let started = Date()
            let run = try spawn(
                "/usr/bin/env",
                [
                    "-u", "TMPDIR",
                    "PATH=\(stub.root.path):/usr/bin:/bin",
                    desk.script("prune-tmpdir"), "--timeout", "\(timeout)",
                ]
            )
            let elapsed = Date().timeIntervalSince(started)
            #expect(elapsed < TimeInterval(timeout) + StallStub.bound)
            #expect(run.status == SIGALRM, "\(run.stdout)\(run.stderr)")
        }
        // The alarm ends the script alone, never its child.
        try #require(ran, "no timeout outlasted the start").kill()
    }

    /// The rule both timeout suites stand on (#4114): round 1's stub
    /// starts late, during round 2, so it is no proof for round 2
    /// and is killed at the end. Round 3's pid is above any a
    /// process can hold.
    @Test("a round whose stub never ran is no proof")
    func missedRoundIsRetried() throws {
        let desk = try ExecTestsPruneTmpdir.makeDesk()
        defer { desk.remove() }
        let late = Process()
        late.executableURL = URL(fileURLWithPath: "/bin/sleep")
        late.arguments = ["\(Int(StallStub.bound))"]
        var stubs: [StallStub] = []
        var rounds: [Int] = []
        let ran = try StallStub.firstThatRan(in: desk.root) {
            stub,
            timeout in
            stubs.append(stub)
            rounds.append(timeout)
            try stub.install(as: "getconf")
            if rounds.count == 2 {
                try late.run()
                try Data("\(late.processIdentifier)".utf8)
                    .write(to: stubs[0].pidFile)
            } else if rounds.count == 3 {
                try Data("900000".utf8).write(to: stub.pidFile)
            }
        }
        #expect(ran?.pid == 900_000)
        #expect(rounds == Array(StallStub.timeouts.prefix(3)))
        // Left alone, it exits by itself at the bound.
        try #require(late.processIdentifier != 0)
        late.waitUntilExit()
        #expect(late.terminationReason == .uncaughtSignal)
        let none = StallStub.firstThatRan(in: desk.root) { _, _ in
            try? FileManager.default.removeItem(at: desk.root)
        }
        #expect(none == nil)
    }
}

import Foundation
import Testing

/// `scripts/gate-lock`'s record of each turn at the gate (#4014),
/// on `PruneDesk`'s own gate dir, never the machine's. Named into
/// the `ExecTests` partition: it holds real child processes.
@Suite("gate-lock logs each turn at the gate")
struct ExecTestsGateLockLog {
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

    private func gate(
        _ command: [String],
        on desk: PruneDesk
    ) throws -> ScriptRun {
        var env = desk.environment
        env["KIWIDESK_GATE_PRUNE_BELOW_GB"] = "0"
        return try spawn(
            "/bin/bash",
            [desk.script("gate-lock").path] + command,
            environment: env,
            currentDirectory: desk.repo
        )
    }

    private func seconds(_ key: String, in field: String?) -> Int? {
        guard let field, field.hasPrefix("\(key)=") else { return nil }
        return Int(field.dropFirst(key.count + 1))
    }

    /// The gate hook wraps a whole shell line, so the kind is read
    /// out of it and the line itself never reaches the log. Exit 75
    /// is the gated command's own here, not a give-up.
    @Test("a turn logs its acquire and its release")
    func turnLogsBothEnds() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let run = try gate(
            ["bash", "-c", "sleep 1; : swift test secret; exit 75"],
            on: desk
        )
        #expect(run.status == 75, "\(run.stderr)")
        #expect(!run.stderr.contains("gave up"), "\(run.stderr)")
        let turns = turns(desk)
        try #require(turns.count == 2, "\(turns)")
        let (acquire, release) = (turns[0], turns[1])
        #expect(acquire[1] == "acquire")
        #expect(release[1] == "release")
        #expect(acquire[2].hasPrefix("pid="))
        #expect(acquire[2] == release[2])
        #expect(acquire[3] == "kind=swift-test")
        #expect(release[3] == "kind=swift-test")
        #expect(acquire[4] == "tree=repo")
        #expect(release[4] == "tree=repo")
        #expect(seconds("wait", in: acquire.last) != nil, "\(acquire)")
        // The default wait, pinned: #4140 judged it on this log.
        #expect(seconds("limit", in: acquire[5]) == 7200, "\(acquire)")
        let hold = try #require(seconds("hold", in: release.last))
        #expect(hold >= 1)
        #expect(!turns.joined().contains { $0.contains("secret") })
    }

    /// Without its line the longest waits would be the ones missing.
    @Test("a give-up logs its wait, a nested call nothing")
    func giveUpLogsItsWait() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        let nested = try desk.gateLock(lowDisk: false, nested: true)
        #expect(nested.status == 0, "\(nested.stderr)")
        #expect(turns(desk).isEmpty)
        let holder = try desk.hold(
            "/usr/bin/lockf",
            ["-k", desk.lock.path, "/bin/cat"]
        )
        defer { holder.release() }
        try desk.waitUntilGateHeld()
        let refused = try desk.gateLock(lowDisk: false, wait: "1")
        #expect(refused.status == 75, "\(refused.stderr)")
        #expect(refused.stderr.contains("gave up"), "\(refused.stderr)")
        let turns = turns(desk)
        try #require(turns.count == 1, "\(turns)")
        #expect(turns[0][1] == "giveup")
        #expect(seconds("limit", in: turns[0][5]) == 1, "\(turns)")
        let wait = try #require(seconds("wait", in: turns[0].last))
        #expect(wait >= 1)
    }

    /// The record is never worth the gate.
    @Test("a log that cannot be written leaves the gate working")
    func unwritableLogIsHarmless() throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        try FileManager.default.createDirectory(
            at: desk.root.appendingPathComponent(
                "gate/kiwidesk-gate.log"
            ),
            withIntermediateDirectories: true
        )
        let run = try desk.gateLock(lowDisk: false)
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout == "gated\n", "\(run.stdout)")
        let holder = try desk.hold(
            "/usr/bin/lockf",
            ["-k", desk.lock.path, "/bin/cat"]
        )
        defer { holder.release() }
        try desk.waitUntilGateHeld()
        let refused = try desk.gateLock(lowDisk: false, wait: "1")
        #expect(refused.status == 75, "\(refused.stderr)")
    }

    /// A filtered run and the whole suite load the machine too
    /// differently to share a kind.
    @Test(
        "the kind tells the commands apart",
        arguments: [
            (": swift test --filter x", "swift-test-filtered"),
            (": swift build; : swift test", "swift-build+swift-test"),
            (": scripts/release.sh", "release.sh"), (":", "bash"),
        ]
    )
    func kindTellsCommandsApart(
        _ line: String,
        _ kind: String
    ) throws {
        let desk = try PruneDesk()
        defer { desk.remove() }
        _ = try gate(["bash", "-c", line], on: desk)
        let kinds = turns(desk).map { $0[3] }
        #expect(kinds == ["kind=\(kind)", "kind=\(kind)"])
    }
}

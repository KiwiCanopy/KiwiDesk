import Foundation
import Testing

@testable import KiwiDeskCore

extension Result {
    fileprivate var succeeded: Bool {
        if case .success = self { return true }
        return false
    }
}

extension ExecLauncher.Outcome {
    fileprivate var isStarted: Bool {
        if case .started = self { return true }
        return false
    }
}

/// In-flight dedup + default-timeout behavior for `KiwiDesk.exec`
/// (#467). Kept separate from `ExecTests` so neither file nears the
/// line ceiling (split-early convention).
@MainActor
private func makeCore() -> KiwiCore {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-exec-dedup-\(UUID().uuidString)"
        )
    let core = makeTestCore(configDirectory: directory)
    core.loadConfig()
    return core
}

/// Named under the `ExecTests` prefix so every suite that spawns
/// real shell children through the production exec path lands in
/// the same `--filter ExecTests` / `--skip ExecTests` partition
/// (the CI split): as `ExecDedupTests` it silently escaped the
/// skip and ran its `sleep 5` children in the main pass.
@Suite("Exec dedup & default timeout", .serialized)
@MainActor
struct ExecTestsDedup {
    @Test("dedup skips a command already in flight")
    func dedupSkipsInFlight() {
        let core = makeCore()
        // First launch takes the slot; the identical second is
        // skipped, leaving exactly one child.
        let first = core.exec.launch("sleep 5", dedup: true)
        #expect(first.isStarted)
        let second = core.exec.launch("sleep 5", dedup: true)
        #expect(second == .skipped)
        #expect(core.exec.runningCount == 1)
    }

    @Test("dedup:false lets identical commands run in parallel")
    func noDedupAllowsParallel() {
        let core = makeCore()
        core.exec.launch("sleep 5", dedup: false)
        core.exec.launch("sleep 5", dedup: false)
        #expect(core.exec.runningCount == 2)
    }

    @Test("dedup clears once the in-flight child is reaped")
    func dedupClearsAfterReap() async throws {
        let core = makeCore()
        // A fast child holds the dedup slot only until it reaps;
        // afterwards the same command may launch again.
        core.exec.launch("true", dedup: true)
        await core.exec.untilIdle()
        let again = core.exec.launch("true", dedup: true)
        #expect(again.isStarted)
    }

    @Test("KiwiDesk.exec dedups identical commands by default")
    func luaExecDedupsByDefault() throws {
        let core = makeCore()
        let lua = try #require(core.lua)
        #expect(lua.run("p1 = KiwiDesk.exec('sleep 5')").succeeded)
        #expect(
            lua.run(
                """
                n2 = select('#', KiwiDesk.exec('sleep 5'))
                p2, e2 = KiwiDesk.exec('sleep 5')
                """
            ).succeeded
        )
        // First poke gets a pid; a skip is no refusal (#4074).
        if case .number(let pid) = lua.global("p1") {
            #expect(pid > 0)
        } else {
            Issue.record("expected a pid for the first exec")
        }
        #expect(lua.global("n2") == .number(1))
        #expect(lua.global("p2") == .bool(false))
        #expect(lua.global("e2") == .none)
        #expect(core.exec.runningCount == 1)
    }

    /// The reason reaches the script and the log, once each (#4074).
    @Test("a command that cannot start is refused with its reason")
    func failedStartIsRefused() throws {
        let core = makeCore()
        let lua = try #require(core.lua)
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        core.exec.onLog = { logs.append($0) }
        core.exec.shell = "/nonexistent/sh"
        guard case .failed(let reason) = core.exec.launch("true") else {
            Issue.record("a missing shell started")
            return
        }
        #expect(reason.hasPrefix("failed to start 'true': "))
        #expect(logs.isEmpty)

        #expect(lua.run("p, e = KiwiDesk.exec('true')").succeeded)

        #expect(lua.global("p") == .none)
        #expect(lua.global("e") == .string(reason))
        #expect(logs == ["exec(): \(reason)"])
        #expect(core.exec.runningCount == 0)
    }

    /// No child ran, so nothing else frees the callback (#4074).
    @Test("a callback is let go when no child runs")
    func callbackIsReleased() throws {
        let core = makeCore()
        let lua = try #require(core.lua)
        core.onLog = { _ in }
        core.exec.onLog = { _ in }
        let chunk = """
            held = held or setmetatable({}, { __mode = 'k' })
            do
                local own = {}
                local call = function() return own end
                held[call] = true
                KiwiDesk.exec('sleep 5', call)
            end
            collectgarbage()
            collectgarbage()
            left = 0
            for _ in pairs(held) do left = left + 1 end
            """
        #expect(lua.run("KiwiDesk.exec('sleep 5')").succeeded)
        #expect(lua.run(chunk).succeeded)
        #expect(lua.global("left") == .number(0))

        core.exec.shell = "/nonexistent/sh"
        let failing = chunk.replacingOccurrences(
            of: "sleep 5",
            with: "true"
        )
        #expect(lua.run(failing).succeeded)
        #expect(lua.global("left") == .number(0))
    }

    @Test("dedup=false via the fourth arg runs both")
    func luaExecDedupOptOut() throws {
        let core = makeCore()
        let lua = try #require(core.lua)
        #expect(
            lua.run(
                "KiwiDesk.exec('sleep 5', nil, nil, false)"
            ).succeeded
        )
        #expect(
            lua.run(
                "KiwiDesk.exec('sleep 5', nil, nil, false)"
            ).succeeded
        )
        #expect(core.exec.runningCount == 2)
    }

    @Test("launcher warns once the outstanding count crosses 20")
    func warnsAtThreshold() {
        let core = makeCore()
        var logs: [String] = []
        core.exec.onLog = { logs.append($0) }
        for _ in 0..<20 {
            core.exec.launch("sleep 5", dedup: false)
        }
        #expect(core.exec.runningCount == 20)
        #expect(
            logs.contains { $0.contains("children outstanding") }
        )
    }

    @Test("explicit timeout 0 disables the watchdog, not instant-kill")
    func zeroTimeoutMeansNoLimit() async throws {
        let core = makeCore()
        let lua = try #require(core.lua)
        // 0 must map to "no watchdog", NOT a 0-second deadline that
        // SIGTERMs the child immediately. A long-lived child proves
        // it by gap: a mis-parsed 0-as-deadline would terminate and
        // reap well within reapGrace (2s), while no-limit keeps it
        // running. The long child cannot red a correct parse; only
        // an isolated run reds a mis-parse, since under full-suite
        // load the reap may land after this test's check (#344).
        let script =
            "z = KiwiDesk.exec('sleep \(execStarvationGap)', nil, 0)"
        #expect(lua.run(script).succeeded)
        #expect(core.exec.runningCount == 1)
        guard case .number(let pid) = lua.global("z") else {
            Issue.record("expected a pid for an accepted exec")
            return
        }
        #expect(pid > 0)
        defer { kill(pid_t(pid), SIGTERM) }
        try await Task.sleep(nanoseconds: 2_500_000_000)
        #expect(core.exec.runningCount == 1)
    }
}

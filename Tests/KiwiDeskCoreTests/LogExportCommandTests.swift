import Foundation
import Testing

@testable import KiwiDeskCore

/// `export_log` (#4364): what it refuses, and the reply that waits
/// for the file. The log tool is a fake.
@Suite("export_log (#4364)")
@MainActor
struct LogExportCommandTests {
    private func core(
        answering stdout: String = "a line\n",
        status: Int32 = 0
    ) -> KiwiCore {
        let core = makeTestCore()
        core.appVerbs.logQuery = LogExport { _ in
            LogExport.ToolResult(
                status: status,
                stdout: Data(stdout.utf8),
                stderr: Data("no store\n".utf8)
            )
        }
        return core
    }

    private func scratch() -> URL {
        testTemporaryDirectory
            .appendingPathComponent("kiwi-log-verb-\(UUID().uuidString)")
    }

    private func request(_ args: [JSONValue]) -> CommandRequest {
        CommandRequest(command: KiwiCore.exportLogCommand, args: args)
    }

    /// The reply the socket sends once the work has ended.
    private func late(_ answer: SocketAnswer) async throws
        -> CommandResponse
    {
        guard case .later(let work) = answer else {
            throw CancellationError()
        }
        return await work.value
    }

    @Test("the reply waits for the file and names it")
    func writes() async throws {
        let core = core()
        let url = scratch()
        defer { try? FileManager.default.removeItem(at: url) }
        let answer = core.socketAnswer(
            request([.string(url.path), .string("since_launch")])
        )
        let reply = try await late(answer)
        #expect(
            reply.data
                == .object(["path": .string(url.path), "lines": .number(1)])
        )
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(text.hasSuffix("a line\n"))
        #expect(core.appVerbs.running.isEmpty)
    }

    @Test("a caller with no socket hears that it started")
    func directCaller() async throws {
        let core = core()
        let url = scratch()
        defer { try? FileManager.default.removeItem(at: url) }
        let reply = core.execute(
            KiwiCore.exportLogCommand,
            args: [.string(url.path)]
        )
        #expect(reply.data == .object(["result": .string("started")]))
        _ = await core.appVerbs.running[KiwiCore.exportLogCommand]?.value
        #expect(FileManager.default.fileExists(atPath: url.path))
        // The next request does not inherit the owed reply.
        guard
            case .now = core.socketAnswer(CommandRequest(command: "version"))
        else {
            Issue.record("`version` waited for the export")
            return
        }
    }

    @Test("a second export is refused while one runs")
    func oneAtATime() async throws {
        let core = core()
        let url = scratch()
        defer { try? FileManager.default.removeItem(at: url) }
        let first = core.socketAnswer(request([.string(url.path)]))
        #expect(
            core.execute(
                KiwiCore.exportLogCommand,
                args: [.string(url.path)]
            ) == .fail("export_log is already running")
        )
        #expect(try await late(first).isSuccess)
        let again = core.socketAnswer(request([.string(url.path)]))
        #expect(try await late(again).isSuccess)
    }

    @Test("an empty log and a refused tool fail, and the log says so")
    func failures() async throws {
        for (core, words) in [
            (core(answering: ""), "no file was written"),
            (core(status: 64), "no store"),
        ] {
            var logged: [String] = []
            core.onLog = { logged.append($0) }
            let url = scratch()
            let reply = try await late(
                core.socketAnswer(request([.string(url.path)]))
            )
            #expect(reply.error?.contains(words) == true)
            #expect(logged.contains { $0.contains(words) })
            #expect(!FileManager.default.fileExists(atPath: url.path))
        }
    }

    @Test("a tool past its limit is named, not its error type")
    func timedOut() async throws {
        let core = makeTestCore()
        core.appVerbs.logQuery = LogExport { _ in
            throw ToolRun.TimedOut()
        }
        let reply = try await late(
            core.socketAnswer(request([.string(scratch().path)]))
        )
        #expect(reply.error?.contains("longer than 10 minutes") == true)
        #expect(reply.error?.contains("TimedOut") == false)
    }

    @Test("a relative path, no path and an unknown range are refused")
    func arguments() {
        let core = core()
        for args: [JSONValue] in [
            [], [.string("")], [.string("log.txt")],
            [.string("/a.txt"), .string("yesterday")],
            [.string("/a.txt"), .string("last_hour"), .string("x")],
        ] {
            let reply = core.execute(KiwiCore.exportLogCommand, args: args)
            #expect(!reply.isSuccess)
            #expect(core.appVerbs.running.isEmpty)
        }
    }

    @Test("a late reply keeps the change report")
    func changeReport() async throws {
        let core = core()
        let url = scratch()
        defer { try? FileManager.default.removeItem(at: url) }
        let answer = core.socketAnswer(
            .reporting(
                KiwiCore.exportLogCommand,
                args: [.string(url.path)]
            )
        )
        #expect(try await late(answer).changes != nil)
    }

    @Test("a slow command is waited for past its own limit")
    func answerLimit() throws {
        let limit = try #require(
            APIReference.answerLimit(of: KiwiCore.exportLogCommand)
        )
        #expect(Double(limit) > LogExport.toolLimit)
        for slow in SlowCommand.allCases {
            #expect(APIReference.dispatchable.contains(slow.rawValue))
        }
        #expect(APIReference.answerLimit(of: "version") == nil)
    }
}

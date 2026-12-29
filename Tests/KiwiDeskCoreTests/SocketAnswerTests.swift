import Foundation
import Testing

@testable import KiwiDeskCore

/// A reply that waits (#4364): the connection keeps its order, every
/// other one goes on, and an act after the reply runs once it was
/// sent.
@Suite("Socket answers that wait (#4364)", .serialized)
@MainActor
struct SocketAnswerTests {
    /// Opened by the test to let the slow command end.
    @MainActor
    private final class Gate {
        private var waiter: CheckedContinuation<Void, Never>?
        private var isOpen = false

        func wait() async {
            guard !isOpen else { return }
            await withCheckedContinuation { waiter = $0 }
        }

        func open() {
            isOpen = true
            waiter?.resume()
            waiter = nil
        }
    }

    private func server(
        _ path: String,
        gate: Gate,
        after: @escaping @MainActor () -> Void = {}
    ) -> SocketServer {
        let server = SocketServer(path: path)
        server.handler = { request in
            let reply = CommandResponse.ok(.string(request.command))
            switch request.command {
            case "slow":
                return .later(
                    Task {
                        await gate.wait()
                        return reply
                    }
                )
            case "last": return .nowThen(reply, after)
            default: return .now(reply)
            }
        }
        return server
    }

    @Test("a line behind a late reply waits; another connection does not")
    func order() async throws {
        let path = Self.path()
        let gate = Gate()
        let server = server(path, gate: gate)
        try server.start()
        defer { server.stop() }
        let replies = try await Task.detached {
            () async throws -> [String?] in
            let first = try await Self.connect(to: path)
            for command in ["slow", "after", "slow", "end"] {
                try first.send(CommandRequest(command: command))
            }
            // Answered while the first connection waits.
            let other = try await Self.connect(to: path)
                .roundTrip(CommandRequest(command: "other"))
            await gate.open()
            var lines = [other.data?.stringValue]
            for _ in 0..<4 {
                let line = try first.readLine() ?? ""
                lines.append(
                    try JSONDecoder().decode(
                        CommandResponse.self,
                        from: Data(line.utf8)
                    ).data?.stringValue
                )
            }
            return lines
        }.value
        #expect(replies == ["other", "slow", "after", "slow", "end"])
    }

    @Test("an act after the reply runs once the caller has it")
    func actAfterReply() async throws {
        let path = Self.path()
        var acted = false
        let server = server(path, gate: Gate()) { acted = true }
        try server.start()
        defer { server.stop() }
        let reply = try await Task.detached {
            try await Self.connect(to: path)
                .roundTrip(CommandRequest(command: "last"))
        }.value
        #expect(reply.data == .string("last"))
        #expect(await pollUntil { acted })
    }

    private static func path() -> String {
        testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-\(UUID().uuidString.prefix(8)).sock"
            ).path
    }

    /// Off the main actor, whose queue the server answers on.
    @concurrent private nonisolated static func connect(
        to path: String
    ) async throws -> SocketClient {
        var client: SocketClient?
        _ = await pollUntil {
            client = try? SocketClient(path: path)
            return client != nil
        }
        guard let client else {
            throw SocketError.connectFailed("timeout")
        }
        return client
    }
}

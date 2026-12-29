import Foundation

/// How the socket answers one request (#4364). A command's own work
/// runs before the answer is made; only the reply may wait.
public enum SocketAnswer {
    case now(CommandResponse)
    /// The reply once slow work has ended. The connection's later
    /// lines wait for it, since a reply names no request.
    case later(Task<CommandResponse, Never>)
    /// The reply, then the act once it was handed over, for a command
    /// that ends the process.
    case nowThen(CommandResponse, @MainActor () -> Void)
}

/// What a dispatch arm leaves for the socket beside the reply it
/// returns to a direct caller.
enum DeferredReply {
    case later(Task<CommandResponse, Never>)
    case afterSend(@MainActor () -> Void)
}

extension KiwiCore {
    /// `answer` for the socket, with the reply an arm put off.
    func socketAnswer(_ request: CommandRequest) -> SocketAnswer {
        appVerbs.deferred = nil
        let response = answer(request)
        defer { appVerbs.deferred = nil }
        switch appVerbs.deferred {
        case nil:
            return .now(response)
        case .later(let work):
            let changes = response.changes
            return .later(
                Task {
                    var late = await work.value
                    late.changes = changes
                    return late
                }
            )
        case .afterSend(let act):
            return .nowThen(response, act)
        }
    }
}

extension APIReference {
    /// The seconds a caller waits for a command whose reply is put
    /// off, past the work's own limit; nil for every other command.
    public static func answerLimit(of command: String) -> Int? {
        slowCommands[command]
    }

    static let slowCommands: [String: Int] = [
        KiwiCore.exportLogCommand: Int(LogExport.toolLimit) + 20
    ]
}

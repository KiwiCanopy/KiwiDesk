import Foundation

/// How the socket answers one request (#4364). Work a late reply
/// waits for runs after the dispatch returned, so it changes no
/// setting and no layout: the change report and the undo step are
/// both closed by then.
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
        appVerbs.socketListens = true
        defer {
            appVerbs.deferred = nil
            appVerbs.socketListens = false
        }
        let response = answer(request)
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

/// The commands whose reply waits for slow work. `replyLater` takes
/// nothing else, so each names its limit here.
enum SlowCommand: String, CaseIterable {
    case exportLog = "export_log"
    case setOpenAtLogin = "set_open_at_login"
    case setLookWallpaper = "look.set_wallpaper"

    /// The seconds a caller waits, past the work's own limit where it
    /// has one.
    var answerLimit: Int {
        switch self {
        case .exportLog: return Int(LogExport.toolLimit) + 20
        // `launchctl` answers it, which has no limit
        // (`ServiceManager`).
        case .setOpenAtLogin: return 60
        // macOS may ask for access to the picture's folder.
        case .setLookWallpaper: return 120
        }
    }
}

extension APIReference {
    /// The seconds a caller waits for a command whose reply is put
    /// off; nil for every other command.
    public static func answerLimit(of command: String) -> Int? {
        SlowCommand(rawValue: command)?.answerLimit
    }
}

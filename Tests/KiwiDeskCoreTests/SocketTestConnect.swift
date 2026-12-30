import Foundation

@testable import KiwiDeskCore

/// Seconds a socket test's read waits for a reply. It only ends a
/// hang, so it is far longer than the whole target runs: the server
/// answers on the main actor, which a starved runner can hold for
/// minutes (#4466).
let socketTestReadLimit = 1200

/// A client on `path`. The listener binds asynchronously, off the main
/// queue, so connecting retries until it answers. `@concurrent`
/// because a client must never be held on the main actor: its reads
/// block, and the server it is waiting on processes on the main queue.
@concurrent nonisolated func connectTestSocket(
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
    client.setTimeout(seconds: socketTestReadLimit)
    return client
}

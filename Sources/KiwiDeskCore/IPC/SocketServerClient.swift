import Foundation
import Network

/// One connected socket client.
@MainActor
final class SocketServerClient {
    let id = UUID()
    let connection: NWConnection
    var sinkToken: UUID?
    /// A reply still owed, and the lines waiting behind it (#4364).
    var owesReply = false
    /// The caller sends no more. It may still read: `nc` closes its
    /// sending side at once and waits for the reply.
    private var ended = false
    /// Sends not handed over yet, which a cancel may drop.
    private var unsent = 0
    var held: [String] = []
    var onLine: @MainActor (String) -> Void = { _ in }
    /// The caller's side ended, so no event is owed any more.
    var onEnded: @MainActor () -> Void = {}
    var onClosed: @MainActor () -> Void = {}

    private var lines = LineBuffer()

    init(connection: NWConnection) {
        self.connection = connection
    }

    func receive() {
        connection.receive(
            minimumIncompleteLength: 1,
            maximumLength: 65_536
        ) { [weak self] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let data {
                    for line in self.lines.append(data) {
                        self.onLine(line)
                    }
                }
                self.ended = isComplete || error != nil
                self.readOn()
            }
        }
    }

    /// Reads on, or closes a connection that ended once every reply
    /// was handed over. While a reply is owed it does neither, so at
    /// most one read's lines wait behind it, and a caller that left
    /// is let go when the work ends.
    func readOn() {
        guard !owesReply else { return }
        guard ended else { return receive() }
        onEnded()
        if unsent == 0 { onClosed() }
    }

    /// Sends one line; `then` runs once it was handed over, or
    /// failed to be.
    func send(
        _ payload: some Encodable,
        then: (@MainActor () -> Void)? = nil
    ) {
        guard
            var data = try? JSONEncoder().encode(payload)
        else {
            then?()
            return
        }
        data.append(0x0A)
        unsent += 1
        connection.send(
            content: data,
            completion: .contentProcessed { [weak self] _ in
                MainActor.assumeIsolated {
                    then?()
                    guard let self else { return }
                    self.unsent -= 1
                    if self.ended { self.readOn() }
                }
            }
        )
    }
}

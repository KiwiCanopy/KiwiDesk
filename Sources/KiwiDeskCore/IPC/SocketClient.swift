import Foundation

public enum SocketError: Error, Equatable {
    case pathTooLong
    case connectFailed(String)
    case sendFailed
    case closed
}

/// Blocking UNIX domain socket client for CLI process.
public final class SocketClient {
    private let fd: Int32
    private var buffer = Data()

    public init(path: String) throws {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let maxLength = MemoryLayout.size(
            ofValue: address.sun_path
        )
        guard path.utf8.count < maxLength else {
            throw SocketError.pathTooLong
        }
        withUnsafeMutableBytes(
            of: &address.sun_path
        ) { raw in
            path.utf8CString.withUnsafeBytes { source in
                raw.copyMemory(
                    from: UnsafeRawBufferPointer(
                        rebasing: source.prefix(maxLength)
                    )
                )
            }
        }

        fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw SocketError.connectFailed("socket()")
        }
        // An app gone mid-send must cost EPIPE, never the CLI
        // process (#2870).
        var on: Int32 = 1
        setsockopt(
            fd,
            SOL_SOCKET,
            SO_NOSIGPIPE,
            &on,
            socklen_t(MemoryLayout<Int32>.size)
        )
        let size = socklen_t(
            MemoryLayout<sockaddr_un>.size
        )
        let result = withUnsafePointer(to: &address) {
            pointer in
            pointer.withMemoryRebound(
                to: sockaddr.self,
                capacity: 1
            ) {
                connect(fd, $0, size)
            }
        }
        guard result == 0 else {
            // Do NOT close here (#489): throwing init runs deinit,
            // avoiding double-close EXC_GUARD crashes on recycled fds.
            throw SocketError.connectFailed(
                String(cString: strerror(errno))
            )
        }
    }

    deinit {
        Darwin.close(fd)
    }

    /// Whether a send to a closed peer fails with EPIPE rather than
    /// raising SIGPIPE; read back from the socket itself.
    var ignoresBrokenPipe: Bool {
        var value: Int32 = 0
        var size = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &value, &size)
        return value != 0
    }

    /// Bounds every later send and read to `seconds`; a read that
    /// times out ends like EOF. For a caller that must not hang
    /// on an app that does not answer (#930).
    public func setTimeout(seconds: Int) {
        var limit = timeval(tv_sec: seconds, tv_usec: 0)
        let size = socklen_t(MemoryLayout<timeval>.size)
        for option in [SO_RCVTIMEO, SO_SNDTIMEO] {
            setsockopt(fd, SOL_SOCKET, option, &limit, size)
        }
    }

    public func send(_ request: CommandRequest) throws {
        var data = try JSONEncoder().encode(request)
        data.append(0x0A)
        let sent = data.withUnsafeBytes { raw in
            write(fd, raw.baseAddress, raw.count)
        }
        guard sent == data.count else {
            throw SocketError.sendFailed
        }
    }

    /// Closes the sending side alone, as `nc` does once its input
    /// ends; replies still arrive.
    func finishSending() { shutdown(fd, SHUT_WR) }

    /// Blocks until one full line arrives (nil on EOF).
    public func readLine() throws -> String? {
        while true {
            if let newline = buffer.firstIndex(of: 0x0A) {
                let raw = buffer[
                    buffer.startIndex..<newline
                ]
                buffer.removeSubrange(
                    buffer.startIndex...newline
                )
                return String(data: raw, encoding: .utf8)
            }
            var chunk = [UInt8](repeating: 0, count: 65_536)
            let count = read(fd, &chunk, chunk.count)
            if count > 0 {
                buffer.append(
                    contentsOf: chunk[0..<count]
                )
            } else {
                return nil
            }
        }
    }

    /// Sends a request and decodes the single response line.
    public func roundTrip(
        _ request: CommandRequest
    ) throws -> CommandResponse {
        try send(request)
        guard let line = try readLine(),
            let data = line.data(using: .utf8)
        else {
            throw SocketError.closed
        }
        return try JSONDecoder().decode(
            CommandResponse.self,
            from: data
        )
    }
}

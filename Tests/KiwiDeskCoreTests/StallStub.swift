import Foundation

/// A command that records its pid and then sleeps, for the prune
/// scripts' timeouts (#3186, #4114). A loaded machine can spend a
/// whole timeout before the stub starts, and such a round says
/// nothing, so a suite judges only one whose `pid` is there.
struct StallStub {
    /// The slack a loaded machine gets to end a script past its
    /// timeout.
    static let bound: TimeInterval = 30
    /// What a missed round retries with, in seconds.
    static let timeouts = [1, 4, 16, 64]

    let root: URL
    var pidFile: URL { root.appendingPathComponent("stall") }

    /// Puts the stub in `root`, which goes ahead on the PATH, under
    /// `name`. Its output is detached, so a survivor cannot hold a
    /// pipe open, and one that starts after `root` is gone ends.
    func install(as name: String) throws {
        let files = FileManager.default
        try files.createDirectory(
            at: root,
            withIntermediateDirectories: true
        )
        let stub = root.appendingPathComponent(name)
        try """
        #!/bin/sh
        echo $$ > "\(pidFile.path)" || exit 1
        exec /bin/sleep 3600 < /dev/null > /dev/null 2>&1
        """.write(to: stub, atomically: true, encoding: .utf8)
        try files.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: stub.path
        )
    }

    /// Runs `round` with each timeout, handing it a stub of its own,
    /// until one's stub ran, and answers that stub; nil when none
    /// did. A stub that started late in a missed round is killed and
    /// is no proof for the next.
    static func firstThatRan(
        in root: URL,
        _ round: (StallStub, _ timeout: Int) throws -> Void
    ) rethrows -> StallStub? {
        var missed: [StallStub] = []
        defer { for stub in missed { stub.kill() } }
        for timeout in timeouts {
            let stub = StallStub(
                root: root.appendingPathComponent("round-\(timeout)")
            )
            try round(stub, timeout)
            if stub.pid != nil { return stub }
            missed.append(stub)
        }
        return nil
    }

    /// Ends the sleeping stub, where the script under test leaves it.
    func kill() {
        if let pid { _ = Darwin.kill(pid, SIGKILL) }
    }

    /// The sleeping stub's pid; nil while it has not started.
    var pid: pid_t? {
        guard let text = try? String(contentsOf: pidFile, encoding: .utf8)
        else { return nil }
        return pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Whether the stub is gone within the poll; kills a survivor
    /// so it cannot outlive the test. Nil when it never ran. Its
    /// sleep is far longer than a stretched poll, so a stub that is
    /// gone was ended.
    func ends() -> Bool? {
        guard let pid else { return nil }
        if pollBlocking({ Darwin.kill(pid, 0) != 0 }) { return true }
        kill()
        return false
    }
}

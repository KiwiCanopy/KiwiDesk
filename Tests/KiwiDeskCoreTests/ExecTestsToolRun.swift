import Darwin
import Foundation
import Testing

@testable import KiwiDeskCore

/// `ToolRun.capture` against real children (#4015).
@Suite("ToolRun captures a tool's output")
struct ExecTestsToolRun {
    @Test("status and both streams come back apart")
    func streamsApart() throws {
        let run = try ToolRun.capture(
            "/bin/sh",
            ["-c", "echo out; echo err >&2; exit 3"],
            timeout: nil
        )
        #expect(run.status == 3)
        #expect(String(decoding: run.stdout, as: UTF8.self) == "out\n")
        #expect(String(decoding: run.stderr, as: UTF8.self) == "err\n")
    }

    /// A pipe holds 64 KB; the child stops there until it is read.
    /// The timeout only ends a deadlock.
    @Test("a child filling both pipes finishes", arguments: ["", " >&2"])
    func fullPipesDrain(first: String) throws {
        let write = "head -c 300000 /dev/zero"
        let second = first.isEmpty ? " >&2" : ""
        let run = try ToolRun.capture(
            "/bin/sh",
            ["-c", "\(write)\(first); \(write)\(second)"],
            timeout: 60
        )
        #expect(run.stdout.count == 300_000)
        #expect(run.stderr.count == 300_000)
    }

    @Test("a tool that does not start throws, never times out")
    func missingToolThrows() {
        #expect {
            try ToolRun.capture("/nonexistent/tool", [], timeout: 60)
        } throws: {
            !($0 is ToolRun.TimedOut)
        }
    }

    @Test("a child past the timeout is ended and throws")
    func timeoutEndsTheChild() throws {
        let notes = Notes()
        defer { notes.remove() }
        #expect(throws: ToolRun.TimedOut.self) {
            try ToolRun.capture(
                "/bin/sh",
                ["-c", "echo $$ > \(notes.path); exec sleep 60"],
                timeout: 1
            )
        }
        // A loaded machine may end it before it noted its pid.
        if let pid = notes.pid {
            #expect(pollBlocking { kill(pid, 0) != 0 })
        }
    }

    /// The child exits at once and leaves a process holding stdout:
    /// a cut-off list must never read as the whole one.
    @Test("a pipe held open past the timeout throws")
    func heldPipeThrows() throws {
        let notes = Notes()
        defer { notes.remove() }
        #expect(throws: ToolRun.TimedOut.self) {
            try ToolRun.capture(
                "/bin/sh",
                ["-c", "sleep 60 & echo $! > \(notes.path); echo part"],
                timeout: 1
            )
        }
    }

    /// Where a child writes the pid of what must not outlive the
    /// test; `remove` ends it.
    private struct Notes {
        let path: String

        init() {
            path =
                testTemporaryDirectory
                .appendingPathComponent("toolrun-\(UUID().uuidString)")
                .path
        }

        var pid: pid_t? {
            (try? String(contentsOfFile: path, encoding: .utf8))
                .flatMap {
                    pid_t($0.trimmingCharacters(in: .whitespacesAndNewlines))
                }
        }

        func remove() {
            if let pid { kill(pid, SIGKILL) }
            try? FileManager.default.removeItem(atPath: path)
        }
    }
}

import Dispatch
import Foundation
import os

/// Runs a system tool, waits for it and returns what it wrote
/// (#4015). Every blocking spawn whose output is read goes through
/// here (`ToolSpawnCensusTests`): both pipes drain while the child
/// runs, since a child that fills one stops until it is read.
/// `ExecLauncher` is the launcher that does not wait.
enum ToolRun {
    struct Result: Sendable {
        let status: Int32
        let stdout: Data
        let stderr: Data
    }

    /// The child, or a process it left holding a pipe, outlasted
    /// the timeout.
    struct TimedOut: Error {}

    /// Blocks the calling thread until the child has exited and
    /// closed both streams. Throws `Process.run()`'s own error where
    /// it did not start, and `TimedOut` past `timeout` seconds, the
    /// child told to terminate; nil waits for as long as it runs.
    static func capture(
        _ tool: String,
        _ arguments: [String],
        timeout: TimeInterval?
    ) throws -> Result {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        // Not `waitUntilExit()`, which turns the run loop of a
        // caller on the main thread.
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        let deadline: DispatchTime =
            timeout.map { .now() + $0 } ?? .distantFuture
        try process.run()
        let stdout = Drain(out)
        let stderr = Drain(err)
        guard exited.wait(timeout: deadline) == .success else {
            process.terminate()
            throw TimedOut()
        }
        guard let stdout = stdout.data(by: deadline),
            let stderr = stderr.data(by: deadline)
        else { throw TimedOut() }
        return Result(
            status: process.terminationStatus,
            stdout: stdout,
            stderr: stderr
        )
    }

    /// One pipe read to its end on a thread of its own, which
    /// outlives a run that timed out.
    private final class Drain: Sendable {
        private let read = OSAllocatedUnfairLock(initialState: Data())
        private let done = DispatchSemaphore(value: 0)

        init(_ pipe: Pipe) {
            let handle = pipe.fileHandleForReading
            DispatchQueue.global(qos: .userInitiated).async { [self] in
                let data = handle.readDataToEndOfFile()
                read.withLock { $0 = data }
                done.signal()
            }
        }

        /// The whole stream; nil where it was still open at
        /// `deadline`.
        func data(by deadline: DispatchTime) -> Data? {
            guard done.wait(timeout: deadline) == .success else {
                return nil
            }
            return read.withLock { $0 }
        }
    }
}

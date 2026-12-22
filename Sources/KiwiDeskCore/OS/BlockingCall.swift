import Dispatch

/// Runs a call that blocks on another process — an AX request, a
/// WindowServer read, a command line tool — on a dispatch thread
/// and suspends the caller. The task pool has one thread per core,
/// so a hung app answering a few of these on it would hold every
/// other task (#4015).
public enum BlockingCall {
    public static func run<T: Sendable>(
        qos: DispatchQoS.QoSClass,
        _ call: @escaping @Sendable () -> T
    ) async -> T {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: qos).async {
                continuation.resume(returning: call())
            }
        }
    }
}

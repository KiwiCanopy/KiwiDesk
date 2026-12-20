/// What an animation frame asks of its window (#4060). The engine
/// names the frame; the frame applier chooses the AX calls, from
/// what it last wrote to that window.
public enum FrameWrite: Sendable, Equatable {
    /// Mid-flight, size unchanged: the position alone.
    case move
    /// Mid-flight, size changed: the applier may write the size
    /// alone where its last write left the origin there.
    case flight
    /// Starts, ends or replaces an animation: always the whole
    /// frame, so a clamp or a drifted origin converges.
    case whole

    /// Whether the frame writes a size at all.
    public var setsSize: Bool { self != .move }
}

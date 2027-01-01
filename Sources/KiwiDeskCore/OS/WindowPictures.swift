import CoreGraphics

/// Live pictures of windows for one opening of the Space overview
/// (#4528). Make one per opening and let it go at the close.
///
/// `want(_:)` is the only door. Each wanted window gets a still,
/// then a stream; one that leaves the set loses its stream, also
/// one whose start has not returned yet, which is stopped when it
/// does. A window of another shape than its stream began with gets a
/// new one (#4576). A window whose stream fails keeps its last picture
/// and is not tried again.
@MainActor
public final class WindowPictures {
    public struct Want: Sendable, Equatable {
        public let window: WindowID
        /// Pixels. A still and a stream start with it, and a stream
        /// starts anew when its proportions change.
        public let size: CGSize
        /// False takes the still alone, for a window that needs no
        /// stream yet or delivers none.
        public let live: Bool

        public init(window: WindowID, size: CGSize, live: Bool = true) {
            self.window = window
            self.size = size
            self.live = live
        }

        /// Whether `size` has the same proportions, each of the four
        /// numbers being a whole pixel.
        fileprivate func hasShape(of size: CGSize) -> Bool {
            let (own, other) = (self.size, size)
            let most = max(own.width, own.height, other.width, other.height)
            return abs(own.width * other.height - own.height * other.width)
                <= 2 * most
        }
    }

    private enum Phase {
        /// Both carry their start's number: a stream may report its
        /// end after the window has a newer one.
        case starting(Int)
        /// The size is the one it began with.
        case running(Int, any WindowPictureStream, CGSize)
        /// Its pictures count no more.
        case stopping
        /// Has its still and wants no stream; one wanted live since
        /// starts afresh.
        case still
        case failed
    }

    /// Starts under way at once: each is a WindowServer call.
    static let startsAtOnce = 4

    public var onPicture: @MainActor (WindowID, WindowPicture) -> Void =
        { _, _ in }
    /// Why an opening gets no further picture.
    public enum End: Sendable, Equatable {
        /// The user stopped the capture from macOS.
        case stopped
        /// The permission is gone.
        case denied
    }

    public var onEnded: @MainActor (End) -> Void = { _ in }

    private let access: ScreenCaptureAccess
    private let backend: any WindowPictureBackend
    private var wanted: [Want] = []
    private var phases: [WindowID: Phase] = [:]
    /// Windows that have had a still, so a return streams at once.
    private var pictured: Set<WindowID> = []
    private var lastStart = 0
    private var ended = false

    public convenience init() {
        self.init(access: .live, backend: ScreenCaptureBackend())
    }

    init(access: ScreenCaptureAccess, backend: any WindowPictureBackend) {
        self.access = access
        self.backend = backend
    }

    isolated deinit { stopAll() }

    /// Streams exactly `windows`, started in the order given. Empty
    /// stops everything: the first act of a close.
    public func want(_ windows: [Want]) {
        guard !ended else { return }
        // Ahead of any capture call, whose first may prompt.
        guard windows.isEmpty || access.isGranted() else {
            end(.denied)
            return
        }
        wanted = windows
        for (id, phase) in phases {
            switch phase {
            case .running(_, let stream, let size)
            where !keepsStream(id, of: size):
                stop(stream, of: id)
            case .still where streams(id):
                phases[id] = nil
            default: break
            }
        }
        startNext()
    }

    private func isWanted(_ id: WindowID) -> Bool {
        wanted.contains { $0.window == id }
    }

    private func streams(_ id: WindowID) -> Bool {
        wanted.contains { $0.window == id && $0.live }
    }

    /// Whether a stream begun with `size` is the one `id` needs now:
    /// drawn much larger than it began, it would be soft.
    private func keepsStream(_ id: WindowID, of size: CGSize) -> Bool {
        wanted.contains {
            $0.window == id && $0.live && $0.hasShape(of: size)
                && $0.size.width <= size.width * 1.5
        }
    }

    private func startNext() {
        var free =
            Self.startsAtOnce
            - phases.values.count {
                if case .starting = $0 { true } else { false }
            }
        for want in wanted where free > 0 && phases[want.window] == nil {
            lastStart += 1
            phases[want.window] = .starting(lastStart)
            free -= 1
            start(want, number: lastStart)
        }
    }

    private func start(_ want: Want, number: Int) {
        let backend = backend
        let id = want.window
        let needsStill = !pictured.contains(id)
        let mailbox = WindowPictureMailbox()
        let deliver: @Sendable (WindowPicture) -> Void = {
            [weak self] picture in
            guard mailbox.put(picture) else { return }
            Task { @MainActor in
                guard let newest = mailbox.take() else { return }
                self?.receive(newest, number, of: id)
            }
        }
        let stopped: @Sendable (WindowPictureStop) -> Void = {
            [weak self] reason in
            Task { @MainActor in self?.stopped(id, number, reason) }
        }
        // Weak across each wait: a close must not wait for a start.
        Task { [weak self] in
            do {
                if needsStill, let still = try await backend.still(of: want) {
                    self?.receive(still, number, of: id)
                }
            } catch {
                self?.end(.denied)
                return
            }
            guard let now = self?.goesLive(id) else { return }
            let stream = try? await backend.start(
                now,
                deliver: deliver,
                stopped: stopped
            )
            guard let self else {
                await stream?.stop()
                return
            }
            self.started(stream, number, now.size, of: id)
        }
    }

    /// After the still: what to stream, as wanted by now, since the
    /// size can have changed meanwhile; nil for no stream.
    private func goesLive(_ id: WindowID) -> Want? {
        if !ended,
            let now = wanted.first(where: { $0.window == id && $0.live })
        {
            return now
        }
        // Scrolled away in between: a return starts afresh.
        phases[id] = isWanted(id) ? .still : nil
        startNext()
        return nil
    }

    private func started(
        _ stream: (any WindowPictureStream)?,
        _ number: Int,
        _ size: CGSize,
        of id: WindowID
    ) {
        defer { startNext() }
        guard let stream else {
            phases[id] = .failed
            return
        }
        // It stopped on its own before its start returned.
        guard case .starting = phases[id] else {
            Task { await stream.stop() }
            return
        }
        phases[id] = .running(number, stream, size)
        if ended || !keepsStream(id, of: size) { stop(stream, of: id) }
    }

    private func stop(_ stream: any WindowPictureStream, of id: WindowID) {
        phases[id] = .stopping
        Task { [weak self] in
            await stream.stop()
            self?.didStop(id)
        }
    }

    private func didStop(_ id: WindowID) {
        guard case .stopping = phases[id] else { return }
        phases[id] = nil
        startNext()
    }

    private func receive(
        _ picture: WindowPicture,
        _ number: Int,
        of id: WindowID
    ) {
        guard !ended, isWanted(id), isCurrent(number, of: id) else { return }
        pictured.insert(id)
        onPicture(id, picture)
    }

    private func stopped(
        _ id: WindowID,
        _ number: Int,
        _ reason: WindowPictureStop
    ) {
        if isCurrent(number, of: id) { phases[id] = .failed }
        switch reason {
        case .byUser: end(.stopped)
        case .denied: end(.denied)
        case .failed: startNext()
        }
    }

    private func isCurrent(_ number: Int, of id: WindowID) -> Bool {
        switch phases[id] {
        case .starting(let now), .running(let now, _, _): now == number
        default: false
        }
    }

    private func end(_ why: End) {
        guard !ended else { return }
        ended = true
        wanted = []
        stopAll()
        onEnded(why)
    }

    private func stopAll() {
        for (id, phase) in phases {
            guard case .running(_, let stream, _) = phase else { continue }
            phases[id] = .stopping
            Task { await stream.stop() }
        }
    }
}

import AppKit

/// Polls the Accessibility grant and fires on every change of it.
@MainActor
public final class PermissionMonitor {
    public typealias Access = AccessibilityAccess

    /// Fired with the old access and the new one.
    public var onChange: @MainActor (Access, Access) -> Void = { _, _ in }

    public private(set) var access: Access
    public var isTrusted: Bool { access.allowsManaging }
    private var timer: Timer?
    private let interval: TimeInterval
    private let read: () -> Access

    public init(
        interval: TimeInterval = 2.0,
        read: @escaping () -> Access = { Access.current() }
    ) {
        self.interval = interval
        self.read = read
        self.access = read()
    }

    /// Starts polling. Safe to call repeatedly.
    public func start() {
        guard timer == nil else { return }
        let timer = Timer(
            timeInterval: interval,
            repeats: true
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.poll()
            }
        }
        // Lets macOS join this wake with others.
        timer.tolerance = interval / 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Opens System Settings at the Accessibility pane, which
    /// macOS 27.3 answers with System & App Protection Override.
    public static func openSystemSettings() {
        let url =
            "x-apple.systempreferences:"
            + "com.apple.preference.security"
            + "?Privacy_Accessibility"
        guard let target = URL(string: url) else { return }
        SystemSettingsPane.open(target)
    }

    func poll() {
        let now = read()
        guard now != access else { return }
        let old = access
        access = now
        onChange(old, now)
    }
}

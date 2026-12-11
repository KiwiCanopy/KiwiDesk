import CoreGraphics
import Foundation

/// Puts the key on a screen's desktop itself, so Finder never picks
/// one of its own windows for it (#3848). It checks where the key went
/// and activates Finder where the desktop did not take it.
@MainActor
final class DesktopKeyHandOver {
    /// Who holds the app's key.
    enum Key: Equatable {
        case window(CGWindowID)
        /// The app answered, and no window of its own has it.
        case desktop
        /// The app did not answer, which proves nothing.
        case unanswered
    }

    /// Every machine touch, so a test drives the order.
    struct Machine {
        var key: @MainActor (pid_t) async -> Key
        var release: @MainActor (CGWindowID) -> Void
        /// Gives the key to the desktop, or back to the window named.
        var take: @MainActor (CGWindowID?) -> Void
        var bringForward: @MainActor () -> Void
        var activate: @MainActor () -> Void
        var front: @MainActor () -> pid_t?
        var sleep: @MainActor (Duration) async -> Void
    }

    /// How long Finder gets between giving the key up and taking it,
    /// one entry per attempt: 5 ms lost 1 in 10 and 10 ms none
    /// (macOS 27.2, #3848).
    static let gaps: [Duration] = [.milliseconds(20), .milliseconds(60)]
    /// The desktop read as the key about 20 ms after the last record.
    static let settle: Duration = .milliseconds(60)

    private(set) var task: Task<Void, Never>?

    /// `standing` answers whether the desktop is still owed the key.
    /// `onTaken` names the window that gave it up, nil once given back.
    /// `onSent` runs as each front switch is sent, whose report is
    /// KiwiDesk's own; `onLanded` once the desktop reads as the key,
    /// and never behind the fallback, which gives no proof.
    func run(
        app: pid_t,
        machine: Machine,
        standing: @escaping @MainActor () -> Bool,
        onTaken: @escaping @MainActor (CGWindowID?) -> Void,
        onSent: @escaping @MainActor () -> Void,
        onLanded: @escaping @MainActor () -> Void,
        onLog: @escaping @MainActor (String) -> Void
    ) {
        task?.cancel()
        let before = machine.front()
        // The user's own app switch ends it as a newer focus does.
        let owed: @MainActor () -> Bool = {
            let front = machine.front()
            return !Task.isCancelled && standing()
                && (front == before || front == app)
        }
        task = Task { @MainActor in
            var key = Key.unanswered
            for gap in Self.gaps {
                key = await machine.key(app)
                guard owed() else { return }
                if case .window(let old) = key {
                    machine.release(old)
                    onTaken(old)
                    await machine.sleep(gap)
                    guard owed() else {
                        // Never leave the app without a key window,
                        // nor take it off one clicked meanwhile.
                        let now = await machine.key(app)
                        if [key, .desktop, .unanswered].contains(now) {
                            machine.take(old)
                            onTaken(nil)
                        }
                        return
                    }
                    machine.take(nil)
                }
                onSent()
                machine.bringForward()
                await machine.sleep(Self.settle)
                key = await machine.key(app)
                guard owed() else { return }
                if key == .desktop, machine.front() == app {
                    onLanded()
                    return
                }
            }
            // An activation could take the key off the desktop again.
            guard key != .unanswered || machine.front() != app else {
                onLog("focus: the desktop's app did not answer, left as is")
                return
            }
            onLog("focus: the desktop took no key, activating its app")
            onSent()
            machine.activate()
        }
    }
}

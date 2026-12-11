import CoreGraphics
import Foundation

/// Puts the key on a screen's desktop itself, so Finder never picks
/// one of its own windows for it (#3848). It checks where the key went
/// and activates Finder where the desktop did not take it. It also
/// gives the key back once the user leaves: both move Finder's key
/// window, so one owner keeps them from running beside each other.
@MainActor
final class DesktopKeyHandOver {
    /// Who holds the app's key.
    enum Key: Equatable {
        case window(CGWindowID)
        /// The app names the desktop, no window of its own.
        case desktop
        /// The app names nothing: its window let go, or it is in the
        /// background. No landing, since a take that failed reads so.
        case nothing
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
        /// False where it stood down.
        var activate: @MainActor () -> Bool
        var front: @MainActor () -> pid_t?
        var sleep: @MainActor (Duration) async -> Void
    }

    /// The machine half of giving the key back.
    struct Return {
        var key: @MainActor (pid_t) async -> Key
        var front: @MainActor () -> pid_t?
        /// False where it wrote nothing: the window is gone or
        /// minimized, or its app did not answer.
        var makeMain: @MainActor (WindowID) async -> Bool
    }

    /// The window an app's desktop took the key from. Finder keeps the
    /// desktop as its key window, so without the give-back ⌘Tab to
    /// Finder ends there (macOS 27.2, 2026-12-12).
    struct Owed: Equatable {
        let app: pid_t
        var window: WindowID
    }

    /// What the hand-over asks and tells its owner.
    struct Hooks {
        /// Whether the desktop is still owed the key.
        var standing: @MainActor () -> Bool
        /// Whether KiwiDesk's own earlier raise brought an app forward,
        /// which is no app switch of the user's.
        var raised: @MainActor (pid_t) -> Bool
        /// Runs ahead of each attempt, whose report is KiwiDesk's own,
        /// and behind a fallback that ran.
        var onSent: @MainActor () -> Void
        /// It ended with the app never brought forward, so the app's
        /// next report is none of its own.
        var onUnsent: @MainActor () -> Void
        /// The desktop read as the key. Never behind the fallback,
        /// which gives no proof.
        var onLanded: @MainActor () -> Void
        var log: @MainActor (String) -> Void
    }

    /// How long Finder gets between giving the key up and taking it,
    /// one entry per attempt: 5 ms lost 1 in 10 and 10 ms none
    /// (macOS 27.2, #3848).
    static let gaps: [Duration] = [.milliseconds(20), .milliseconds(60)]
    /// The desktop read as the key about 20 ms after the last record.
    static let settle: Duration = .milliseconds(60)

    /// The window owed its key, across hand-overs that find the
    /// desktop holding it already.
    var owed: Owed?
    private(set) var task: Task<Void, Never>?
    /// The last give-back. Never cleared, so it says nothing about
    /// whether one is under way.
    private(set) var returning: Task<Void, Never>?

    /// Waits for what it replaces, so no older step lands behind it.
    func run(app: pid_t, machine: Machine, hooks: Hooks) {
        let older = [task, returning]
        older.forEach { $0?.cancel() }
        let before = machine.front()
        task = Task { @MainActor in
            for step in older { await step?.value }
            await handOver(app, from: before, machine, hooks)
        }
    }

    private func handOver(
        _ app: pid_t,
        from before: pid_t?,
        _ machine: Machine,
        _ hooks: Hooks
    ) async {
        var sent = false
        // The user's own app switch ends it as a newer focus does, one
        // to the app itself too until KiwiDesk brought it forward.
        func stands() -> Bool {
            guard !Task.isCancelled, hooks.standing() else { return false }
            let front = machine.front()
            return front == before || (sent && front == app)
                || front.map { $0 != app && hooks.raised($0) } ?? false
        }
        var key = Key.unanswered
        for gap in Self.gaps {
            key = await machine.key(app)
            guard stands() else {
                if !sent { hooks.onUnsent() }
                return
            }
            hooks.onSent()
            if case .window(let old) = key {
                owed = Owed(app: app, window: WindowID(old))
                machine.release(old)
                await machine.sleep(gap)
                guard stands() else {
                    if !sent { hooks.onUnsent() }
                    await restore(old, of: app, machine)
                    return
                }
                machine.take(nil)
            }
            machine.bringForward()
            sent = true
            await machine.sleep(Self.settle)
            key = await machine.key(app)
            guard stands() else { return }
            if key == .desktop, machine.front() == app {
                hooks.onLanded()
                return
            }
        }
        // An activation could take the key off the desktop again.
        guard key != .unanswered || machine.front() != app else {
            hooks.log("focus: the desktop's app did not answer, left as is")
            return
        }
        hooks.log("focus: the desktop took no key, activating its app")
        if machine.activate() { hooks.onSent() }
    }

    /// Leaves no app without a key window, nor takes the key off a
    /// window clicked meanwhile. A newer hand-over wants it released.
    private func restore(
        _ old: CGWindowID,
        of app: pid_t,
        _ machine: Machine
    ) async {
        guard !Task.isCancelled else { return }
        let now = await machine.key(app)
        guard !Task.isCancelled else { return }
        owed = nil
        if case .window(let other) = now, other != old { return }
        machine.take(old)
    }

    /// Gives the key back once another app is in front, behind a
    /// hand-over still running. An app that does not answer, or that is
    /// in front after all, keeps the debt for the next leave.
    func giveBack(
        _ machine: Return,
        log: @escaping @MainActor (String) -> Void
    ) {
        guard owed != nil else { return }
        let older = [task, returning]
        returning?.cancel()
        returning = Task { @MainActor in
            for step in older { await step?.value }
            guard !Task.isCancelled, let debt = owed else { return }
            let key = await machine.key(debt.app)
            guard !Task.isCancelled, owed == debt, key != .unanswered,
                machine.front() != debt.app
            else { return }
            owed = nil
            if case .window = key { return }
            if await machine.makeMain(debt.window) {
                log("focus: w\(debt.window.raw) is its app's key again")
            }
        }
    }
}

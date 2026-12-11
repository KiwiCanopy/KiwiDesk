import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Finder's window gets its key back once the user leaves the desktop
/// (#3848), and never beside a hand-over.
@Suite("The desktop gives Finder's key back (#3848)")
@MainActor
struct DesktopKeyReturnTests {
    private nonisolated static let app: pid_t = 900_001
    private nonisolated static let finder: pid_t = 900_002
    private static let owed = DesktopKeyHandOver.Owed(
        app: finder,
        window: WindowID(7)
    )

    private final class Desk {
        var key = DesktopKeyHandOver.Key.desktop
        var front: pid_t = app
        var steps: [String] = []
        var logs = 0
        var writes = true
        var onRead: () -> Void = {}
        var onSleep: () -> Void = {}
    }

    private func handOver() -> DesktopKeyHandOver {
        let handOver = DesktopKeyHandOver()
        handOver.owed = Self.owed
        return handOver
    }

    private func leave(_ handOver: DesktopKeyHandOver, _ desk: Desk) {
        handOver.giveBack(
            .init(
                key: { _ in
                    desk.onRead()
                    return desk.key
                },
                front: { desk.front },
                makeMain: {
                    desk.steps.append("main \($0.raw)")
                    return desk.writes
                }
            ),
            log: { _ in desk.logs += 1 }
        )
    }

    private func land(_ handOver: DesktopKeyHandOver, _ desk: Desk) {
        handOver.run(
            app: Self.finder,
            machine: .init(
                key: { _ in
                    desk.steps.append("read")
                    return desk.key
                },
                release: { _ in desk.steps.append("release") },
                take: { _ in desk.steps.append("take") },
                bringForward: {
                    desk.front = Self.finder
                    desk.key = .desktop
                },
                activate: { true },
                front: { desk.front },
                sleep: { _ in
                    desk.onSleep()
                    // A real gap suspends, so a give-back may run in it.
                    for _ in 0..<8 { await Task.yield() }
                }
            ),
            hooks: .init(
                standing: { true },
                raised: { _ in false },
                onSent: {},
                onUnsent: {},
                onLanded: {},
                log: { _ in }
            )
        )
    }

    @Test(
        "Leaving gives the window its key back, once",
        arguments: [DesktopKeyHandOver.Key.desktop, .nothing]
    )
    func leavingGivesBack(key: DesktopKeyHandOver.Key) async {
        let desk = Desk()
        desk.key = key
        let handOver = handOver()
        for _ in 0..<2 {
            leave(handOver, desk)
            await handOver.returning?.value
        }
        #expect(desk.steps == ["main 7"])
        #expect(desk.logs == 1)
        #expect(handOver.owed == nil)
    }

    @Test("A window that took no key is not logged as if it had")
    func failedWriteIsSilent() async {
        let desk = Desk()
        desk.writes = false
        let handOver = handOver()
        leave(handOver, desk)
        await handOver.returning?.value
        #expect(desk.steps == ["main 7"])
        #expect(desk.logs == 0)
    }

    @Test("A window the user picked there keeps the key")
    func pickedWindowKeepsTheKey() async {
        let desk = Desk()
        desk.key = .window(9)
        let handOver = handOver()
        leave(handOver, desk)
        await handOver.returning?.value
        #expect(desk.steps.isEmpty)
        #expect(handOver.owed == nil)
    }

    @Test("An app that did not answer is asked on the next leave")
    func silenceKeepsTheDebt() async {
        let desk = Desk()
        desk.key = .unanswered
        let handOver = handOver()
        leave(handOver, desk)
        await handOver.returning?.value
        #expect(desk.steps.isEmpty)
        #expect(handOver.owed == Self.owed)
    }

    /// An older raise lands behind the hand-over, with Finder in front.
    @Test("A late activation gives nothing back under the desktop")
    func appInFrontKeepsTheDesktop() async {
        let desk = Desk()
        desk.front = Self.finder
        let handOver = handOver()
        leave(handOver, desk)
        await handOver.returning?.value
        #expect(desk.steps.isEmpty)
        #expect(handOver.owed == Self.owed)
    }

    /// Finder reads as keyless inside the gap with the old app still in
    /// front, so a give-back there would key the hidden window.
    @Test("A give-back inside a hand-over waits for it")
    func waitsForTheHandOver() async {
        let desk = Desk()
        desk.key = .window(7)
        let handOver = DesktopKeyHandOver()
        var left = false
        desk.onSleep = {
            guard !left else { return }
            left = true
            leave(handOver, desk)
        }
        land(handOver, desk)
        await handOver.task?.value
        await handOver.returning?.value
        #expect(left)
        #expect(desk.steps == ["read", "release", "take", "read"])
        #expect(handOver.owed == Self.owed)
    }

    /// Its write would land behind the desktop's.
    @Test("A newer hand-over stops a give-back, and keeps the debt")
    func newerHandOverStops() async {
        let desk = Desk()
        let handOver = handOver()
        desk.onRead = { land(handOver, desk) }
        leave(handOver, desk)
        await handOver.returning?.value
        await handOver.task?.value
        #expect(desk.steps == ["read", "read"])
        #expect(handOver.owed == Self.owed)
    }
}

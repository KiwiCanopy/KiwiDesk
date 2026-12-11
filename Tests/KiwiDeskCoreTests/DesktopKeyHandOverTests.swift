import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The desktop itself takes the key (#3848): the order Finder needs,
/// the check behind it, the fallback, and the stand-downs.
@Suite("The desktop key hand-over (#3848)")
@MainActor
struct DesktopKeyHandOverTests {
    private nonisolated static let app: pid_t = 900_001
    private nonisolated static let finder: pid_t = 900_002
    private nonisolated static let parked: CGWindowID = 7

    /// A Finder whose key moves only as the script says.
    private final class Desk {
        var steps: [String] = []
        var key: DesktopKeyHandOver.Key
        var front: pid_t
        var standing = true
        /// The attempt the desktop takes the key on; nil for never.
        var takesOn: Int? = 1
        var attempts = 0
        var landed = 0
        var taken: [CGWindowID?] = []
        var comesForward = true
        var onSleep: (Int) -> Void = { _ in }
        private var sleeps = 0

        init(front: pid_t, key: DesktopKeyHandOver.Key) {
            self.front = front
            self.key = key
        }

        func slept(_ time: Duration) {
            steps.append("sleep \(time / .milliseconds(1))")
            sleeps += 1
            onSleep(sleeps)
        }
    }

    private func machine(_ desk: Desk) -> DesktopKeyHandOver.Machine {
        .init(
            key: { _ in desk.key },
            release: { desk.steps.append("release \($0)") },
            take: {
                desk.steps.append($0.map { "back \($0)" } ?? "take")
            },
            bringForward: {
                desk.steps.append("front")
                desk.attempts += 1
                if desk.comesForward { desk.front = Self.finder }
                if desk.attempts == desk.takesOn { desk.key = .desktop }
            },
            activate: { desk.steps.append("activate") },
            front: { desk.front },
            sleep: { desk.slept($0) }
        )
    }

    @discardableResult
    private func run(_ desk: Desk) async -> Int {
        let handOver = DesktopKeyHandOver()
        var sent = 0
        handOver.run(
            app: Self.finder,
            machine: machine(desk),
            standing: { desk.standing },
            onTaken: { desk.taken.append($0) },
            onSent: { sent += 1 },
            onLanded: { desk.landed += 1 },
            onLog: { _ in }
        )
        await handOver.task?.value
        return sent
    }

    @Test(
        "Finder's window gives the key up ahead of the desktop",
        arguments: [app, finder]
    )
    func releaseComesFirst(front: pid_t) async {
        let desk = Desk(front: front, key: .window(Self.parked))
        let sent = await run(desk)
        #expect(
            desk.steps
                == ["release 7", "sleep 20.0", "take", "front", "sleep 60.0"]
        )
        #expect(sent == 1)
    }

    @Test("A Finder with no key window is brought forward at once")
    func nothingToRelease() async {
        let desk = Desk(front: Self.app, key: .desktop)
        await run(desk)
        #expect(desk.steps == ["front", "sleep 60.0"])
    }

    @Test("A key that stayed is asked again with a longer gap")
    func secondAttempt() async {
        let desk = Desk(front: Self.app, key: .window(Self.parked))
        desk.takesOn = 2
        let sent = await run(desk)
        #expect(desk.steps.filter { $0 == "front" }.count == 2)
        #expect(desk.steps.contains("sleep 60.0"))
        #expect(!desk.steps.contains("activate"))
        #expect(sent == 2)
    }

    @Test("A desktop that never takes the key falls back to Finder")
    func fallsBack() async {
        let desk = Desk(front: Self.app, key: .window(Self.parked))
        desk.takesOn = nil
        let sent = await run(desk)
        #expect(desk.steps.filter { $0 == "front" }.count == 2)
        #expect(desk.steps.last == "activate")
        #expect(sent == 3)
    }

    /// The landing ends the echo (#3861), so it is told only where the
    /// desktop was read as the key.
    @Test(
        "The landing is told once, and only for a key that landed",
        arguments: [(1, 1), (2, 1), (nil, 0)] as [(Int?, Int)]
    )
    func landingIsProven(takesOn: Int?, landed: Int) async {
        let desk = Desk(front: Self.app, key: .window(Self.parked))
        desk.takesOn = takesOn
        await run(desk)
        #expect(desk.landed == landed)
    }

    /// Finder is owed the window back once the user leaves it, save
    /// where the hand-over gave it back itself.
    @Test(
        "The window that gave the key up is named",
        arguments: [true, false]
    )
    func takenIsNamed(standing: Bool) async {
        let desk = Desk(front: Self.app, key: .window(Self.parked))
        if !standing { desk.onSleep = { _ in desk.standing = false } }
        await run(desk)
        #expect(desk.taken == (standing ? [Self.parked] : [Self.parked, nil]))
    }

    /// A timeout is no proof, and an activation would hand the key to
    /// Finder's own window again.
    @Test("An app that never answers lands nothing and is left as is")
    func silenceIsNoLanding() async {
        let desk = Desk(front: Self.app, key: .unanswered)
        desk.takesOn = nil
        await run(desk)
        #expect(desk.landed == 0)
        #expect(desk.steps.filter { $0 == "front" }.count == 2)
        #expect(!desk.steps.contains("activate"))
    }

    @Test("A front switch that never came activates the silent app")
    func silenceBehindFallsBack() async {
        let desk = Desk(front: Self.app, key: .unanswered)
        desk.takesOn = nil
        desk.comesForward = false
        await run(desk)
        #expect(desk.steps.last == "activate")
    }

    @Test("A focus that moved on reports no landing")
    func movedOnIsNoLanding() async {
        let desk = Desk(front: Self.app, key: .desktop)
        desk.onSleep = { _ in desk.front = 900_003 }
        await run(desk)
        #expect(desk.landed == 0)
    }

    /// The focus moved on inside the gap: nothing comes forward, and
    /// Finder keeps the key window it had.
    @Test("A focus that moved on gives Finder's window its key back")
    func movedOnInTheGap() async {
        let desk = Desk(front: Self.app, key: .window(Self.parked))
        desk.onSleep = { _ in desk.standing = false }
        let sent = await run(desk)
        #expect(desk.steps == ["release 7", "sleep 20.0", "back 7"])
        #expect(sent == 0)
    }

    @Test("A window clicked inside the gap keeps the key")
    func clickedInTheGap() async {
        let desk = Desk(front: Self.finder, key: .window(Self.parked))
        desk.onSleep = { _ in
            desk.standing = false
            desk.key = .window(8)
        }
        await run(desk)
        #expect(desk.steps == ["release 7", "sleep 20.0"])
    }

    @Test("An app switch behind the front switch is not fought")
    func appSwitchWins() async {
        let desk = Desk(front: Self.app, key: .desktop)
        desk.onSleep = { _ in desk.front = 900_003 }
        await run(desk)
        #expect(desk.steps == ["front", "sleep 60.0"])
    }

    @Test("A newer hand-over replaces the running one")
    func newerReplaces() async {
        let first = Desk(front: Self.app, key: .window(Self.parked))
        let second = Desk(front: Self.app, key: .desktop)
        let handOver = DesktopKeyHandOver()
        for desk in [first, second] {
            handOver.run(
                app: Self.finder,
                machine: machine(desk),
                standing: { true },
                onTaken: { _ in },
                onSent: {},
                onLanded: {},
                onLog: { _ in }
            )
            if desk === first { continue }
            await handOver.task?.value
        }
        for _ in 0..<10 { await Task.yield() }
        #expect(first.steps.isEmpty)
        #expect(second.steps == ["front", "sleep 60.0"])
    }

    @Test("The records name their window and kind")
    func recordLayout() {
        let window: CGWindowID = 0x0102_0304
        let release = SkyLight.KeyRecord.release.bytes(for: window)
        #expect(release.count == 0x100)
        #expect(release[0x04] == 0xf8)
        #expect(release[0x08] == 0x0d)
        #expect(release[0x8a] == 2)
        #expect(Array(release[0x3c..<0x40]) == [4, 3, 2, 1])
        #expect(SkyLight.KeyRecord.take.bytes(for: window)[0x8a] == 1)
        let key = SkyLight.KeyRecord.becomeKey.bytes(for: window)
        #expect(key[0x08] == 1)
        #expect(key[0x3a] == 0x10)
        #expect(key[0x20..<0x30].allSatisfy { $0 == 0xff })
        #expect(
            SkyLight.KeyRecord.becomeKeyDone.bytes(for: window)[0x08] == 2
        )
    }
}

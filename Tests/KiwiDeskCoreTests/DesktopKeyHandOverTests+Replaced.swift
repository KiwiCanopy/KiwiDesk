import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A hand-over another one replaces, from a second switch onto an
/// empty Space inside the first one's tenth of a second (#3848).
extension DesktopKeyHandOverTests {
    @Test("A newer hand-over replaces the running one")
    func newerReplaces() async {
        let first = Desk(front: Self.app, key: .window(Self.parked))
        let second = Desk(front: Self.app, key: .desktop)
        let handOver = DesktopKeyHandOver()
        start(first, on: handOver)
        await run(second, on: handOver)
        #expect(first.steps.isEmpty)
        #expect(second.steps == ["front", "sleep 60.0"])
    }

    /// The newer one wants the window released, and owes it the key.
    @Test("One replaced inside its gap gives nothing back")
    func replacedInTheGap() async {
        let first = Desk(front: Self.app, key: .window(Self.parked))
        let second = Desk(front: Self.app, key: .nothing)
        let handOver = DesktopKeyHandOver()
        first.onSleep = { _ in start(second, on: handOver) }
        await run(first, on: handOver)
        await handOver.task?.value
        #expect(first.steps == ["release 7", "sleep 20.0"])
        #expect(second.steps == ["take", "front", "sleep 60.0"])
        #expect(second.landed == 1)
        #expect(handOver.owed?.window == WindowID(Self.parked))
    }

    /// The newer one sends, so the report it brings is still ours.
    @Test("One replaced inside its gap leaves its stamp to the newer")
    func replacedKeepsTheStamp() async {
        let first = Desk(front: Self.app, key: .window(Self.parked))
        let second = Desk(front: Self.app, key: .nothing)
        let handOver = DesktopKeyHandOver()
        var unsent = 0
        first.onSleep = { _ in start(second, on: handOver) }
        start(first, on: handOver, unsent: { unsent += 1 })
        let older = handOver.task
        await older?.value
        await handOver.task?.value
        #expect(unsent == 0)
        #expect(second.landed == 1)
    }

    /// Back on a Space with windows before the newer one began.
    @Test("One that stands down gives back what the older released")
    func replacedThenLeft() async {
        let first = Desk(front: Self.app, key: .window(Self.parked))
        let second = Desk(front: Self.app, key: .nothing)
        second.standing = false
        let handOver = DesktopKeyHandOver()
        var unsent = 0
        first.onSleep = { _ in
            start(second, on: handOver, unsent: { unsent += 1 })
        }
        await run(first, on: handOver)
        await handOver.task?.value
        #expect(second.steps == ["back 7"])
        #expect(unsent == 1)
        #expect(handOver.owed == nil)
    }

    /// The older one's front switch is KiwiDesk's, not the user's pick.
    @Test("A front switch landing late does not end the newer one")
    func replacedBehindTheSwitch() async {
        let first = Desk(front: Self.app, key: .desktop)
        first.comesForward = false
        let second = Desk(front: Self.app, key: .window(Self.parked))
        second.onRead = { second.front = Self.finder }
        let handOver = DesktopKeyHandOver()
        var unsent = 0
        first.onSleep = { _ in
            start(second, on: handOver, unsent: { unsent += 1 })
        }
        await run(first, on: handOver)
        await handOver.task?.value
        #expect(second.landed == 1)
        #expect(unsent == 0)
    }
}

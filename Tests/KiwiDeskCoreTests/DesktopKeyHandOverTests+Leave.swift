import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What a hand-over leaves behind when the user moves on or Finder
/// stays behind (#3848).
extension DesktopKeyHandOverTests {
    /// Only the switch away is the user's; the debt is the give-back's.
    @Test("A key given to the desktop is not taken back on leaving")
    func takenIsNotRestored() async {
        let desk = Desk(front: Self.app, key: .window(Self.parked))
        desk.takesOn = nil
        var reads = 0
        desk.onRead = {
            reads += 1
            if reads == 3 { desk.front = 900_003 }
        }
        let handOver = DesktopKeyHandOver()
        await run(desk, on: handOver)
        #expect(!desk.steps.contains("back 7"))
        #expect(handOver.owed?.window == WindowID(Self.parked))
    }

    @Test("A desktop key with its app still behind is no landing")
    func backgroundKeyIsNoLanding() async {
        let desk = Desk(front: Self.app, key: .desktop)
        desk.comesForward = false
        await run(desk)
        #expect(desk.landed == 0)
        #expect(desk.steps.last == "activate")
    }
}

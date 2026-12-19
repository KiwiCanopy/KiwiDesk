import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The presses under way (#3951): what has landed leaves, what is
/// still there after the patience says so, and asking again counts.
@Suite("KiwiHub presses under way (#3951)")
struct JumpActsTests {
    private static let mail = JumpActTarget.window(WindowID(1), pid: 10)
    private static let other = JumpActTarget.window(WindowID(3), pid: 10)

    private func press(
        _ act: JumpAct,
        _ target: JumpActTarget = mail,
        until deadline: Double = 2
    ) -> JumpActs.Press {
        JumpActs.Press(
            act: act,
            target: target,
            app: "Mail",
            deadline: deadline
        )
    }

    @Test("a quit not landed in time marks every row of the app")
    func quitMarksTheApp() {
        var acts = JumpActs()
        acts.ask(press(.quit))
        var settled = acts.settle(at: 1.9) { _ in false }
        #expect(settled.late.isEmpty && !settled.landed)
        #expect(acts.stuck(on: Self.mail) == nil)
        settled = acts.settle(at: 2) { _ in false }
        #expect(settled.late.map(\.act) == [.quit])
        #expect(acts.stuck(on: Self.mail)?.act == .quit)
        #expect(acts.stuck(on: Self.other)?.act == .quit)
        #expect(
            acts.stuck(on: .window(WindowID(2), pid: 20)) == nil
        )
    }

    @Test("a close marks its own window alone")
    func closeMarksTheWindow() {
        var acts = JumpActs()
        acts.ask(press(.close))
        _ = acts.settle(at: 2) { _ in false }
        #expect(acts.stuck(on: Self.mail)?.act == .close)
        #expect(acts.stuck(on: Self.other) == nil)
    }

    @Test("a second try counts, from any row of the app")
    func secondTry() {
        var acts = JumpActs()
        acts.ask(press(.quit))
        _ = acts.settle(at: 2) { _ in false }
        #expect(acts.stuck.first?.times == 1)
        acts.ask(press(.quit, Self.other, until: 5))
        let settled = acts.settle(at: 5) { _ in false }
        #expect(settled.late.first?.times == 2)
        #expect(acts.stuck.count == 1)
    }

    @Test("what goes late clears its mark and the footer's line")
    func landsLate() {
        var acts = JumpActs()
        acts.ask(press(.quit))
        acts.notice = acts.settle(at: 2) { _ in false }.late.first
        #expect(acts.notice != nil)
        #expect(!acts.isIdle)
        let settled = acts.settle(at: 9) { _ in true }
        #expect(settled.landed)
        #expect(acts.isIdle && acts.notice == nil)
    }

    @Test("a hide that never lands leaves nothing behind")
    func hideIsDropped() {
        var acts = JumpActs()
        acts.ask(press(.hide))
        let settled = acts.settle(at: 2) { _ in false }
        #expect(settled.late.isEmpty && settled.landed)
        #expect(acts.isIdle)
    }

    /// A quitting app hands macOS's keyboard on; a press long past
    /// does not hold it.
    @Test("the keyboard is taken back only around a press")
    func holdsTheKeyboard() {
        var acts = JumpActs()
        #expect(takes(&acts, [0]) == [false])
        acts.ask(press(.quit))
        #expect(takes(&acts, [1]) == [true])
        #expect(acts.tookKeys)
        _ = acts.settle(at: 1) { _ in true }
        var late = acts
        #expect(takes(&acts, [1.4]) == [true])
        #expect(takes(&late, [1.5]) == [false])
    }

    @Test("a third loss in one press is the user's own")
    func takesTwiceAtMost() {
        var acts = JumpActs()
        acts.ask(press(.quit))
        #expect(takes(&acts, [1, 1, 1]) == [true, true, false])
        acts.ask(press(.close))
        #expect(takes(&acts, [1]) == [true])
    }

    /// Quitting one app after another is what the panel stays for.
    @Test("presses under way together each bring their own two")
    func takesPerPress() {
        var acts = JumpActs()
        acts.ask(press(.quit))
        acts.ask(press(.quit, .window(WindowID(2), pid: 20)))
        #expect(
            takes(&acts, [1, 1, 1, 1, 1])
                == [true, true, true, true, false]
        )
    }

    @Test("a slow quit takes the keyboard back as it ends")
    func slowQuit() {
        var acts = JumpActs()
        acts.ask(press(.quit))
        _ = acts.settle(at: 2) { _ in false }
        // Still there: the user left for its question.
        #expect(takes(&acts, [3]) == [false])
        let taken = acts.takesKeys(at: 3) { _ in true }
        #expect(taken)
    }

    private func takes(_ acts: inout JumpActs, _ times: [Double]) -> [Bool] {
        times.map { acts.takesKeys(at: $0, ended: { _ in false }) }
    }
}

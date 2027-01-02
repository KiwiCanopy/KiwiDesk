import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// ⌘W, ⌘Q, ⌘H and ⌘M on the overview's selected window (#4528).
@Suite("The Space overview's window keys (#4528)")
@MainActor
struct SpaceOverviewActTests {
    private final class Log {
        var acts: [String] = []
        var landed = false
        var refused: (@MainActor (JumpActBlock) -> Void)?
    }

    private func rig(_ log: Log) -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1, 2], isShown: true),
                .init(id: "2", windows: []),
            ]
        ])
        rig.hasEdges = true
        rig.open()
        rig.rest()
        rig.model.actDoors.run = { act, target, refused in
            log.acts.append("\(act) \(target.window?.raw ?? 0)")
            log.refused = refused
        }
        rig.model.actDoors.landed = { _, _ in log.landed }
        return rig
    }

    private func line(_ rig: SpaceOverviewRig) -> [String] {
        SpaceOverviewLine.parts(rig.model).compactMap {
            if case .text(let text) = $0, text != "·" { return text }
            return nil
        }
    }

    private func event(
        _ letter: String,
        _ code: UInt16,
        _ flags: NSEvent.ModifierFlags = .command
    ) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: letter,
            charactersIgnoringModifiers: letter,
            isARepeat: false,
            keyCode: code
        )!
    }

    @Test("⌘ with a letter is the act, the opener's ⌘ still held too")
    func keys() {
        let model = rig(Log()).model!
        let key = { SpaceOverviewController.key(for: $0, in: model) }
        #expect(key(event("w", 13)) == .act(.close))
        #expect(key(event("q", 12)) == .act(.quit))
        #expect(key(event("h", 4)) == .act(.hide))
        #expect(key(event("m", 46)) == .act(.minimize))
        #expect(key(event("n", 45)) == .newSpace)
        #expect(key(event("q", 12, [.command, .shift])) == nil)
        model.latchOpener(.command)
        #expect(key(event("m", 46)) == .act(.minimize))
    }

    @Test("each acts on the selected window once, and nothing closes")
    func acts() {
        let log = Log()
        let rig = rig(log)
        for act in JumpAct.allCases {
            rig.model.press(.act(act))
            rig.model.press(.act(act), repeated: true)
        }
        #expect(
            log.acts == ["quit 1", "hide 1", "close 1", "minimize 1"]
        )
        #expect(rig.closes == 0 && rig.picks.isEmpty)
        #expect(rig.deadKeys == 0)
    }

    @Test("no window selected, or one picked up, and the key is dead")
    func dead() {
        let log = Log()
        let rig = rig(log)
        rig.model.press(.pickUp)
        rig.model.press(.act(.close))
        #expect(rig.deadKeys == 1)
        #expect(rig.model.carry.isActive)
        rig.model.press(.escape)
        rig.model.press(.step(.down))
        #expect(rig.model.selection?.window == nil)
        rig.model.press(.act(.quit))
        #expect(rig.deadKeys == 2)
        #expect(log.acts.isEmpty)
    }

    @Test("a refusal says why in the line, before or after the press")
    func refusals() {
        LocalizationManager.shared.select("en")
        let log = Log()
        let rig = rig(log)
        rig.model.actDoors.refusal = { act, _ in
            act == .quit ? .finder : nil
        }
        rig.model.press(.act(.quit))
        #expect(log.acts.isEmpty)
        #expect(line(rig) == ["App 1: Finder stays open"])
        #expect(rig.spoken.last == "App 1: Finder stays open")
        #expect(rig.deadKeys == 1)
        rig.model.press(.act(.minimize))
        #expect(rig.model.refusal == nil)
        log.refused?(.noMinimizeButton)
        #expect(line(rig) == ["App 1: Can't be minimized"])
        #expect(rig.model.acts.pending.isEmpty)
        // Closed meanwhile, the answer says nothing.
        rig.model.press(.act(.close))
        let said = rig.spoken.count
        rig.model.end()
        log.refused?(.noCloseButton)
        #expect(rig.model.refusal == nil && rig.spoken.count == said)
    }

    @Test("an app still there is said to be, until the next key")
    func stays() {
        LocalizationManager.shared.select("en")
        let before = JumpActs.uptime
        defer { JumpActs.uptime = before }
        var now: TimeInterval = 100
        JumpActs.uptime = { now }
        let log = Log()
        let rig = rig(log)
        rig.model.press(.act(.quit))
        now += 1
        rig.model.settleActs()
        #expect(rig.model.acts.notice == nil)
        now += 2
        rig.model.settleActs()
        #expect(line(rig).first?.hasPrefix("App 1 hasn't quit yet.") == true)
        #expect(rig.spoken.last == "App 1: Hasn't quit yet")
        rig.model.press(.step(.right))
        rig.model.press(.step(.left))
        #expect(line(rig).first == "Hasn't quit yet")
        log.landed = true
        rig.model.settleActs()
        #expect(line(rig).first == "↩")
        #expect(rig.model.acts.isIdle)
    }

    @Test(
        "an app still there does not take the carry's line",
        arguments: [false, true]
    )
    func staysWhileCarrying(inHand: Bool) throws {
        LocalizationManager.shared.select("en")
        let before = JumpActs.uptime
        defer { JumpActs.uptime = before }
        var now: TimeInterval = 100
        JumpActs.uptime = { now }
        let rig = rig(Log())
        rig.model.press(.act(.quit))
        if inHand {
            let from = try #require(rig.middle(of: 1))
            #expect(rig.model.pickUp(WindowID(1), at: from))
        } else {
            rig.model.press(.pickUp)
        }
        let carrying = line(rig)
        now += 3
        rig.model.settleActs()
        #expect(rig.spoken.last == "App 1: Hasn't quit yet")
        #expect(rig.model.acts.notice == nil)
        #expect(line(rig) == carrying)
    }

    @Test("a press on a window gone meanwhile only reads again")
    func gone() {
        let log = Log()
        let rig = rig(log)
        rig.model.actDoors.stands = { $1.window != WindowID(1) }
        rig.desk[0][0].windows = [2]
        rig.model.press(.act(.minimize))
        #expect(log.acts.isEmpty && rig.deadKeys == 1)
        #expect(rig.model.refusal == nil)
        #expect(rig.model.selection?.window == WindowID(2))
    }

    @Test("selecting, scrolling or a drag takes the notice away")
    func noticeEnds() throws {
        let rig = rig(Log())
        let press = JumpActs.Press(
            act: .quit,
            target: .window(WindowID(1), pid: 1),
            app: "App 1",
            deadline: 0
        )
        let (column, index) = try #require(rig.model.place(of: WindowID(2)))
        rig.model.acts.notice = press
        #expect(!rig.model.offersPictures)
        rig.model.select(WindowID(2), in: index, of: column)
        #expect(rig.model.acts.notice == nil)
        rig.model.acts.notice = press
        let point = try #require(rig.middle(of: 2))
        #expect(rig.model.pickUp(WindowID(2), at: point))
        #expect(rig.model.acts.notice == nil)
        rig.model.drop(cancel: true)
        // ⌘-click on the window selected already: the carry's keys show.
        rig.model.acts.notice = press
        rig.model.togglePick(WindowID(2))
        #expect(rig.model.acts.notice == nil)
    }

    @Test("a landing reads the desk again")
    func rereads() {
        let log = Log()
        let rig = rig(log)
        rig.model.press(.act(.close))
        rig.desk[0][0].windows = [2]
        log.landed = true
        rig.model.settleActs()
        #expect(rig.model.selection?.window == WindowID(2))
        // Unheard, a second ⌘W would close this one.
        #expect(rig.spoken.last?.hasPrefix("Window 2") == true)
    }

    @Test("typing takes the notice away, a match or none")
    func searchEndsNotice() {
        let rig = rig(Log())
        let press = JumpActs.Press(
            act: .quit,
            target: .window(WindowID(1), pid: 1),
            app: "App 1",
            deadline: 0
        )
        for text in ["window 1", "nothing like it"] {
            rig.model.acts.notice = press
            rig.model.search(text)
            #expect(rig.model.acts.notice == nil, "\(text)")
        }
    }

    @Test("the match that takes a closed one's place is spoken once")
    func spokenOnce() throws {
        let rig = rig(Log())
        rig.model.search("window")
        #expect(rig.model.matches.count == 2)
        let gone = try #require(rig.model.selection?.window)
        let said = rig.spoken.count
        rig.desk[0][0].windows.removeAll { WindowID($0) == gone }
        rig.model.reload()
        #expect(rig.model.selection?.window != gone)
        #expect(rig.spoken.count == said + 1)
    }

    @Test("the line shows the keys only while ⌘ alone is held")
    func heldLine() {
        LocalizationManager.shared.select("en")
        let rig = rig(Log())
        let keys = ["⌘Q Quit", "⌘H Hide", "⌘W Close", "⌘M Minimize"]
        #expect(line(rig).first == "↩")
        rig.model.noteModifiers(.command)
        #expect(line(rig) == keys)
        // What would do nothing is not offered.
        rig.model.actDoors.refusal = { act, _ in
            act == .quit ? .finder : nil
        }
        #expect(line(rig) == Array(keys.dropFirst()))
        rig.model.noteModifiers([.command, .shift])
        #expect(line(rig).first == "↩")
        rig.model.noteModifiers([])
        #expect(line(rig).first == "↩")
        // The keys count the opener's ⌘, so the line does.
        rig.model.latchOpener(.command)
        #expect(line(rig) == Array(keys.dropFirst()))
        rig.model.noteModifiers([])
        rig.model.press(.pickUp)
        rig.model.noteModifiers(.command)
        #expect(!line(rig).contains("⌘W Close"))
    }

    @Test("the controller wires KiwiHub's doors, watch and keyboard")
    func wiring() throws {
        func source(_ name: String) throws -> String {
            try SourceScan.blankedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/SpaceOverview/\(name)"
                    )
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let act = try source("SpaceOverviewController+Act.swift")
        for needle in [
            "model.actDoors=.core(core){",
            "{self?.actWatch.start(model)}",
            "keepsKeys||JumpActWatch.takesKeysBack(opening.model)else{"
                + "returnclose()}",
            "handBack.present(opening.keys)",
            "model.noteModifiers(heldModifiers())",
        ] {
            #expect(act.contains(needle), "\(needle)")
        }
        let controller = try source("SpaceOverviewController.swift")
        #expect(controller.contains("wireActs(model)"))
        #expect(
            controller.contains(
                "forpanelinopening.panels+[opening.keys]{"
                    + "panel.onInput={[weakself]inself?.heardInput=$0}"
            )
        )
        #expect(
            controller.contains(
                "permission.standsFirst{[weakself]inself?.show()"
                    + "self?.keepKeys()}"
            )
        )
        #expect(controller.contains("Self.key(for:event,in:model)"))
        #expect(
            try source("SpaceOverviewController+Closing.swift")
                .contains("actWatch.end()")
        )
        // ⌘Q while an input method composes must not reach the menu.
        #expect(
            try source("SpaceOverviewPanel.swift").contains(
                "return(!isComposing()&&onKey(event))||"
                    + "super.performKeyEquivalent(with:event)||"
                    + "MainMenu.performPanelChord(event)||"
                    + "MainMenu.holdsChord(event)"
            )
        )
    }
}

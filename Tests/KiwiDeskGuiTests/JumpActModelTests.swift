import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// ⌘Q, ⌘H and ⌘W in the model (#3951): each asks Core at the press,
/// a held key acts once, a refusal stays in the panel on its row,
/// and a strip tile with no row lends its app to ⌘Q and ⌘H.
/// Main-actor spend: one model per test.
@Suite("KiwiHub quit, hide and close model (#3951)")
@MainActor
struct JumpActModelTests {
    private final class Log {
        var acts: [String] = []
        var dead = 0
        var refused: [String] = []
    }

    private func model(
        _ snapshot: JumpSnapshot = JumpStripTests.snapshot,
        _ log: Log
    ) -> JumpModel {
        let model = JumpModel(
            snapshot: snapshot,
            icons: [:],
            rowCap: 9,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        model.onDeadKey = { log.dead += 1 }
        model.onRefuse = { log.refused.append($0) }
        model.actDoors.run = { act, target, _ in
            log.acts.append("\(act) \(target)")
        }
        model.actDoors.landed = { _, _ in false }
        return model
    }

    @Test("each key acts on the selected row once, held or not")
    func actsOnce() throws {
        let log = Log()
        let model = model(JumpStripTests.snapshot, log)
        let entry = try #require(model.list.selected?.entry)
        let target = JumpActTarget(entry)
        model.handle(.act(.quit), repeated: false)
        model.handle(.act(.quit), repeated: true)
        model.handle(.act(.hide), repeated: false)
        model.handle(.act(.close), repeated: false)
        #expect(
            log.acts == [
                "quit \(target)", "hide \(target)", "close \(target)",
            ]
        )
        #expect(model.acts.pending.count == 3)
    }

    @Test("a refusal stays on its row and says why")
    func refusalStays() {
        LocalizationManager.shared.select("en")
        let log = Log()
        let model = model(JumpStripTests.snapshot, log)
        model.actDoors.refusal = { act, _ in
            act == .quit ? .finder : nil
        }
        model.handle(.act(.quit), repeated: false)
        #expect(log.acts.isEmpty)
        #expect(log.refused == ["Mail: Finder stays open"])
        #expect(model.revealedRow == 0)
        #expect(model.acts.refusal == .finder)
        // Held on, the key leaves its own reason up (#4343).
        model.handle(.act(.quit), repeated: true)
        #expect(model.acts.refusal == .finder)
        // The next key takes the reason away.
        model.handle(.step(1), repeated: false)
        #expect(model.acts.refusal == nil)
    }

    @Test("a missing close button is a refusal after the press")
    func noCloseButton() {
        LocalizationManager.shared.select("en")
        let log = Log()
        let model = model(JumpStripTests.snapshot, log)
        model.actDoors.run = { _, _, refused in refused(.noCloseButton) }
        model.handle(.act(.close), repeated: false)
        #expect(model.acts.refusal == .noCloseButton)
        #expect(model.acts.pending.isEmpty)
    }

    @Test("a tile with no row lends its app; nothing selected beeps")
    func tileAndNothing() {
        let log = Log()
        // Claude's tile holds only the current window: no row.
        let model = model(JumpStripShownTests.snapshot(), log)
        model.clickTile(1)
        #expect(model.list.selection == nil)
        model.handle(.act(.quit), repeated: false)
        #expect(log.acts == ["quit \(JumpActTarget.process(90))"])
        let empty = self.model(
            JumpSnapshot(entries: [], here: "1", hereIcon: nil),
            log
        )
        empty.handle(.act(.hide), repeated: false)
        #expect(log.dead == 1)
    }

    @Test("a quit that lands reads the list again and moves on")
    func landedRereads() throws {
        let log = Log()
        let old = JumpStripTests.snapshot
        let model = model(old, log)
        var gone = false
        model.actDoors.landed = { _, _ in gone }
        model.loadList = {
            let rest = old.entries.filter { $0.app != "Mail" || !gone }
            return (
                JumpSnapshot(entries: rest, here: "1", hereIcon: nil),
                []
            )
        }
        #expect(model.list.selected?.entry.app == "Mail")
        model.handle(.act(.quit), repeated: false)
        model.settleActs()
        #expect(model.list.results.count == 4)
        gone = true
        model.settleActs()
        #expect(model.list.results.map(\.entry.app) == ["Notes", "Notes"])
        #expect(model.list.selected?.entry.title == "Ideas")
        #expect(model.acts.isIdle)
    }

    @Test("Spaces acts on a window inside a Space, never a line")
    func desktops() throws {
        let log = Log()
        let model = model(
            JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            log
        )
        model.desktopsDoors.load = { DesktopsStateTests.overview() }
        model.setScope(.spaces)
        model.handle(.act(.close), repeated: false)
        #expect(log.acts.isEmpty && log.dead == 1)
        model.handle(.openSpace, repeated: false)
        let id = try #require(model.desktops?.state.window)
        model.handle(.act(.close), repeated: false)
        #expect(log.acts.count == 1)
        #expect(log.acts.first?.contains("\(id.raw)") == true)
        // Off while a window rides along.
        model.handle(.pickUp, repeated: false)
        #expect(model.desktops?.state.isCarrying == true)
        model.handle(.act(.quit), repeated: false)
        #expect(log.acts.count == 1)
    }

    @Test("the footer hears which keys act, and Show on a hidden app")
    func footerActs() {
        let log = Log()
        let hidden = JumpStripTests.row(0, pid: 50, "Music", hidden: true)
        let model = model(
            JumpSnapshot(entries: [hidden], here: "1", hereIcon: nil),
            log
        )
        model.actDoors.refusal = { act, _ in
            act == .close ? .appHidden : nil
        }
        #expect(
            model.footerActs
                == JumpFooterActs(
                    live: [.quit, .hide, .minimize],
                    reversed: [.hide]
                )
        )
        model.setScope(.view)
        #expect(model.footerActs == nil)
    }

    /// The line names where to answer the app; the next key ends it.
    @Test("an app still there names itself until the next key")
    func stuckNotice() throws {
        LocalizationManager.shared.select("en")
        let log = Log()
        let model = model(JumpStripTests.snapshot, log)
        model.handle(.act(.quit), repeated: false)
        model.acts = JumpActs()
        let entry = try #require(model.list.selected?.entry)
        // A deadline already past stands in for the two seconds.
        model.acts.ask(
            JumpActs.Press(
                act: .quit,
                target: JumpActTarget(entry),
                app: "Mail",
                deadline: 0
            )
        )
        model.settleActs()
        let notice = try #require(model.acts.notice)
        #expect(
            JumpActText.notice(notice)
                == "Mail hasn't quit yet. It may be asking to save. "
                + "↩ Go to Mail"
        )
        model.handle(.step(1), repeated: false)
        #expect(model.acts.notice == nil)
        #expect(model.acts.stuck.count == 1)
    }
}

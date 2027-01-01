import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A popup listed by a titled rule can close as KiwiHub opens
/// (#4539): its row leaves while the list is untouched, and Return
/// never acts on a window that is gone.
@Suite("KiwiHub drops a row whose window is gone (#4539)", .serialized)
@MainActor
struct JumpGoneRowTests {
    private func row(_ id: UInt32, extra: Bool = false) -> JumpEntry {
        JumpEntry(
            target: .window(WindowID(id)),
            pid: pid_t(id),
            app: "App \(id)",
            title: "Page",
            space: "1",
            spaceIcon: nil,
            status: .shown,
            isExtra: extra
        )
    }

    private func snapshot(without gone: UInt32? = nil) -> JumpSnapshot {
        JumpSnapshot(
            entries: [
                row(1), row(2), row(3, extra: true), row(4, extra: true),
            ].filter { $0.target != gone.map { .window(WindowID($0)) } },
            here: "1",
            hereIcon: nil,
            lastUsed: .window(WindowID(2))
        )
    }

    /// Rows 1 and 2, then the extra ones 3 and 4, on `list`.
    private func model(held: NSEvent.ModifierFlags = []) -> JumpModel {
        JumpModel(
            snapshot: snapshot(),
            icons: [:],
            rowCap: 8,
            modifiers: held
        )
    }

    private func ids(_ model: JumpModel) -> [JumpEntry.Target] {
        model.list.results.map(\.entry.target)
    }

    private func windows(_ ids: UInt32...) -> [JumpEntry.Target] {
        ids.map { .window(WindowID($0)) }
    }

    @Test("an untouched list drops the gone extra row and its tile")
    func dropsAtOnce() {
        let model = model()
        model.holds = { $0 != .window(WindowID(3)) }
        #expect(ids(model) == windows(1, 2, 3, 4))
        model.windowGone()
        #expect(ids(model) == windows(1, 2, 4))
        #expect(model.list.snapshot.apps.map(\.pid) == [1, 2, 4])
        #expect(model.list.selection == 0)
    }

    @Test("a normal window's row stays as the snapshot read it")
    func normalRowStays() {
        let model = model()
        model.holds = { _ in false }
        model.windowGone()
        #expect(ids(model) == windows(1, 2))
    }

    @Test("a held window's row stays, whatever left")
    func heldRowStays() {
        let model = model()
        var changes = 0
        model.onResultsChange = { changes += 1 }
        model.windowGone()
        #expect(ids(model) == windows(1, 2, 3, 4))
        #expect(changes == 0)
    }

    /// Each door a user acts through; a digit after it must hit the
    /// row drawn.
    @Test("after a key, a query or a tile nothing leaves by itself")
    func touchedListStands() {
        let doors: [(JumpModel) -> Void] = [
            { $0.handle(.step(1), repeated: false) },
            { $0.clickTile(3) },
            {
                $0.moveRefusal = { _ in .sticky }
                $0.clickRow(3, pick: .moveHere)
            },
            {
                $0.newWindowRefusal = { _ in .noNewWindow }
                $0.newWindow(tile: 1)
            },
        ]
        for door in doors {
            let model = model()
            door(model)
            let drawn = ids(model)
            #expect(drawn.contains(.window(WindowID(3))))
            model.holds = { $0 != .window(WindowID(3)) }
            model.windowGone()
            #expect(ids(model) == drawn)
        }
        let model = model()
        model.query = "page"
        model.holds = { $0 != .window(WindowID(3)) }
        model.windowGone()
        #expect(ids(model) == windows(1, 2, 3, 4))
        // The next re-rank leaves it out.
        model.query = "pag"
        #expect(ids(model) == windows(1, 2, 4))
    }

    @Test("a side switch leaves it out")
    func sideSwitch() {
        let model = model()
        model.handle(.step(1), repeated: false)
        model.holds = { $0 != .window(WindowID(3)) }
        model.setScope(.shortcuts)
        model.setScope(.windows)
        #expect(ids(model) == windows(1, 2, 4))
    }

    @Test(
        "a pick on a gone row does nothing, and the row leaves",
        arguments: [JumpPick.jump, .moveHere, .swapHere]
    )
    func pickOnGone(_ pick: JumpPick) {
        let model = model()
        var picked: [JumpEntry.Target] = []
        var beeps = 0
        model.onPick = { entry, _ in picked.append(entry.target) }
        model.onDeadKey = { beeps += 1 }
        model.handle(.step(1), repeated: false)
        // A normal window's row too: the read is live.
        model.holds = { $0 != .window(WindowID(2)) }
        model.loadList = { (self.snapshot(without: 2), []) }
        model.pick(1, pick)
        #expect(picked.isEmpty)
        #expect(beeps == 1)
        #expect(ids(model) == windows(1, 3, 4))
        // Or the last-app shortcut would look for it in vain.
        #expect(model.list.snapshot.lastUsed == nil)
        // The neighbour is selected, and picked only by a new press.
        #expect(model.list.selected?.entry.target == .window(WindowID(3)))
        model.handle(.pick(moveHere: false), repeated: false)
        #expect(picked == windows(3))
    }

    @Test(
        "⌘W or ⌘M on a gone row does nothing, and the row leaves",
        arguments: [JumpAct.close, .minimize]
    )
    func actOnGone(_ act: JumpAct) {
        let model = model()
        var asked = 0
        var beeps = 0
        model.actDoors.run = { _, _, _ in asked += 1 }
        model.onDeadKey = { beeps += 1 }
        model.handle(.step(1), repeated: false)
        model.actDoors.stands = { $1.window != WindowID(2) }
        model.loadList = { (self.snapshot(without: 2), []) }
        model.handle(.act(act), repeated: false)
        #expect(asked == 0)
        #expect(beeps == 1)
        #expect(ids(model) == windows(1, 3, 4))
        // The next press is for the row now selected.
        model.handle(.act(act), repeated: false)
        #expect(asked == 1)
    }

    @Test("a modifier latched from the opener is no act, a fresh one is")
    func heldOpener() {
        for (latched, stays) in [(true, false), (false, true)] {
            // The panel opens with the opener's own already held.
            let model = model(held: latched ? .command : [])
            if latched {
                model.latchOpener(.command)
            } else {
                model.noteModifiers(.command)
            }
            model.holds = { $0 != .window(WindowID(3)) }
            model.windowGone()
            #expect(ids(model).contains(.window(WindowID(3))) == stays)
        }
    }

    @Test("an open panel hears a window leave, and wires Core's answer")
    func panelHears() throws {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        core.eventLoop.runningApplications = { [] }
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        core.setAppWide(persisting: false) {
            $0.kiwiHubWindowRules.set(.list, at: "app.test.zen:Menu")
        }
        for id in [1, 2] as [UInt32] {
            core.state.windows.upsert(
                ManagedWindow(
                    id: WindowID(id),
                    pid: 900_001,
                    appName: "Zen",
                    appBundleID: "app.test.zen",
                    title: "Menu \(id)",
                    isFloating: true,
                    isTransientOverlay: true,
                    subrole: "AXUnknown"
                )
            )
            core.state.workspaces.add(WindowID(id), to: "1")
        }
        let controller = JumpPanelController(core: core)
        controller.reduceMotion = { true }
        controller.handBack.isAppActive = { false }
        controller.handBack.nextTurn = { $0() }
        controller.handBack.orderFrontKey = { $0.orderFrontRegardless() }
        controller.after = { _, turn in turn() }
        controller.show(.windows)
        defer { controller.panel?.orderOut(nil) }
        let model = try #require(controller.currentModel)
        #expect(ids(model) == windows(1, 2))
        core.state.windows.remove(WindowID(1))
        core.bus.emit(
            .windowDestroyed,
            data: .object([:]),
            luaArgs: []
        )
        #expect(ids(model) == windows(2))
        // The wired refusals read the row, so a rule's popup stays.
        let row = try #require(model.list.selected?.entry)
        #expect(model.moveRefusal(row) == .extraWindow)
        #expect(model.swapRefusal(row) == .floating)
        // A press on the panel holds the rows until its release.
        controller.panel?.onMouseDown()
        core.state.windows.remove(WindowID(2))
        core.bus.emit(.windowDestroyed, data: .object([:]), luaArgs: [])
        #expect(ids(model) == windows(2))
    }
}

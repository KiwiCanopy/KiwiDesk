import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The panel half of letting go (#3964): the keys are read as the
/// panel gets the keyboard, a quick press never draws it, and what
/// opened it decides whether it waits. Panels are ordered in for
/// real and never keyed, as in `PanelFadeGuardTests`.
@Suite("KiwiHub's panel on let-go (#3964)", .serialized)
@MainActor
struct JumpReleasePanelTests {
    /// The controller with its turns, its draw delay and the keys
    /// down now in hand.
    @MainActor
    private final class Rig {
        let controller: JumpPanelController
        var turns: [@MainActor () -> Void] = []
        var draws: [@MainActor () -> Void] = []
        var held: NSEvent.ModifierFlags = .option
        var picks: [JumpPick] = []

        init() {
            let core = makeTestCore()
            core.tiler.visibleBounds = { _ in
                CGRect(x: 0, y: 25, width: 1440, height: 875)
            }
            core.state.workspaces.ensureSpace("1")
            core.state.workspaces.activate("1")
            let apps: [(UInt32, pid_t, String)] = [
                (8, 900_041, "Mail"), (9, 900_042, "Notes"),
            ]
            for (id, pid, name) in apps {
                core.state.apply(
                    .windowCreated(
                        ManagedWindow(
                            id: WindowID(id),
                            pid: pid,
                            appName: name,
                            appBundleID: "app.test.\(name)"
                        )
                    )
                )
                core.state.workspaces.add(WindowID(id), to: "1")
            }
            controller = JumpPanelController(core: core)
            controller.reduceMotion = { true }
            controller.heldFlags = { [unowned self] in held }
            controller.afterDrawDelay = { [unowned self] in draws.append($0) }
            controller.handBack.isAppActive = { false }
            controller.handBack.nextTurn = { [unowned self] in
                turns.append($0)
            }
            controller.handBack.orderFrontKey = {
                $0.orderFrontRegardless()
            }
        }

        func press(_ combo: String) {
            controller.core.keys.simulatingFire(of: KeyCombo.parse(combo)) {
                controller.toggleLastApp()
            }
            controller.currentModel?.onPick = { [unowned self] in
                picks.append($1)
                _ = $0
                controller.close()
            }
        }

        func turn() {
            let work = turns
            turns = []
            work.forEach { $0() }
        }

        func draw() {
            let work = draws
            draws = []
            work.forEach { $0() }
        }

        func becomeKey() {
            controller.windowDidBecomeKey(
                Notification(name: NSWindow.didBecomeKeyNotification)
            )
            turn()
        }

        var alpha: CGFloat { controller.panel?.alphaValue ?? -1 }
        func end() { controller.panel?.orderOut(nil) }
    }

    private func flagsChanged(_ flags: NSEvent.ModifierFlags) -> NSEvent {
        NSEvent.keyEvent(
            with: .flagsChanged,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: 58
        )!
    }

    @Test("a key let go before the panel had the keyboard still picks")
    func quickPress() {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.turn()
        rig.held = []
        rig.becomeKey()
        #expect(rig.picks == [.jump])
        // Never drawn, the late draw included.
        #expect(rig.alpha == PanelPresence.holdAlpha)
        rig.draw()
        #expect(rig.alpha == PanelPresence.holdAlpha)
        #expect(!rig.controller.isOpen)
    }

    @Test("held past the delay it draws, and the event picks")
    func heldPress() {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.turn()
        rig.becomeKey()
        #expect(rig.alpha == PanelPresence.holdAlpha)
        #expect(!rig.controller.presence.drawn)
        rig.draw()
        #expect(rig.alpha == 1 && rig.controller.presence.drawn)
        #expect(rig.picks.isEmpty)
        rig.controller.panel?.sendEvent(flagsChanged([]))
        #expect(rig.picks == [.jump])
    }

    /// The keyboard never came: the draw looks once more.
    @Test("the draw asks for the keys as well")
    func drawChecks() {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.turn()
        rig.held = []
        rig.draw()
        #expect(rig.picks == [.jump])
    }

    @Test("a second press before the panel is up steps, not reopens")
    func twoQuickPresses() throws {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        let first = try #require(rig.controller.currentModel)
        let tile = first.list.tile
        rig.press("option+tab")
        #expect(rig.controller.currentModel === first)
        #expect(first.list.tile != tile)
    }

    @Test("Hyper's own let-go picks")
    func hyper() {
        let rig = Rig()
        defer { rig.end() }
        rig.held = []
        rig.controller.core.keys.hyperHold.isHeld = true
        rig.press("hyper+tab")
        rig.turn()
        rig.becomeKey()
        rig.draw()
        #expect(rig.picks.isEmpty && rig.alpha == 1)
        rig.controller.core.keys.hyperHold.isHeld = false
        rig.controller.checkRelease()
        #expect(rig.picks == [.jump])
    }

    /// Nothing is held after F5, a key sequence or the CLI.
    @Test("with nothing to hold it draws at once and stays open")
    func nothingToHold() {
        for combo in ["f5", ""] {
            let rig = Rig()
            defer { rig.end() }
            rig.held = []
            rig.press(combo)
            #expect(rig.alpha == 1 && rig.draws.isEmpty, "\(combo)")
            rig.turn()
            rig.becomeKey()
            #expect(rig.picks.isEmpty && rig.controller.isOpen, "\(combo)")
        }
    }

    /// ⌃⌥J opens to search; the last-app key then steps it.
    @Test("KiwiHub opened another way stays open")
    func openedAnotherWay() {
        let rig = Rig()
        defer { rig.end() }
        rig.controller.show()
        rig.turn()
        rig.press("option+tab")
        rig.controller.panel?.sendEvent(flagsChanged([]))
        #expect(rig.picks.isEmpty && rig.controller.isOpen)
    }

    @Test("a mouse press on the panel keeps it open")
    func mousePress() throws {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.turn()
        let panel = try #require(rig.controller.panel)
        let down = try #require(
            NSEvent.mouseEvent(
                with: .leftMouseDown,
                location: .zero,
                modifierFlags: .option,
                timestamp: 0,
                windowNumber: panel.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 1
            )
        )
        panel.sendEvent(down)
        panel.sendEvent(flagsChanged([]))
        #expect(rig.picks.isEmpty && rig.controller.isOpen)
    }

    /// The app's one line no behavior suite reaches.
    @Test("Hyper's let-go reaches the panel")
    func wiring() throws {
        let app = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/AppDelegate.swift")
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(
            app.contains(
                "core.keys.onHyperLetGo={[weakjumpPanel]in"
                    + "jumpPanel?.checkRelease()}"
            )
        )
    }
}

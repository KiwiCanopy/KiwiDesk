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
    final class Rig {
        let controller: JumpPanelController
        var turns: [@MainActor () -> Void] = []
        var waits: [(TimeInterval, @MainActor () -> Void)] = []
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
            controller.after = { [unowned self] in waits.append(($0, $1)) }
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

        private func pass(_ delay: TimeInterval) {
            let due = waits.filter { $0.0 == delay }
            waits.removeAll { $0.0 == delay }
            due.forEach { $0.1() }
        }

        /// The draw delay passes.
        func draw() { pass(JumpPanelController.drawDelay) }
        /// The beat after a let-go passes.
        func settle() { pass(JumpPanelController.settleDelay) }

        func becomeKey() {
            controller.windowDidBecomeKey(
                Notification(name: NSWindow.didBecomeKeyNotification)
            )
            turn()
        }

        var alpha: CGFloat { controller.panel?.alphaValue ?? -1 }
        func end() { controller.panel?.orderOut(nil) }
    }

    func flagsChanged(_ flags: NSEvent.ModifierFlags) -> NSEvent {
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

    func key(
        _ code: UInt16,
        _ characters: String,
        _ flags: NSEvent.ModifierFlags = []
    ) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: code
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
        #expect(rig.picks.isEmpty)
        rig.settle()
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
        rig.settle()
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
        // Undrawn while the beat runs, whichever work comes first.
        #expect(rig.alpha == PanelPresence.holdAlpha)
        rig.settle()
        #expect(rig.picks == [.jump])
        #expect(rig.alpha == PanelPresence.holdAlpha)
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

    /// Nobody can aim at a panel they cannot see.
    @Test("undrawn it lets clicks through, drawn it takes them")
    func clicksWhileUndrawn() {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        #expect(rig.controller.panel?.ignoresMouseEvents == true)
        rig.turn()
        rig.draw()
        #expect(rig.controller.panel?.ignoresMouseEvents == false)
        rig.controller.close()
        rig.press("option+tab")
        rig.controller.close()
        rig.controller.show()
        #expect(rig.controller.panel?.ignoresMouseEvents == false)
    }

    @Test("a close before the panel is up keeps it down")
    func closedWhileArriving() {
        let rig = Rig()
        defer { rig.end() }
        rig.controller.show()
        rig.controller.toggle(.windows)
        rig.turn()
        #expect(!rig.controller.isOpen)
    }

    /// Bound twice, the chord that was pressed is the one named.
    @Test("the footer and the back key read the chord pressed")
    func pressedChord() {
        let rig = Rig()
        defer { rig.end() }
        rig.press("ctrl+option+y")
        let combo = KeyCombo.parse("ctrl+option+y")
        #expect(rig.controller.currentModel?.lastAppCombo == combo)
        #expect(rig.controller.panel?.back() == JumpKey.back(of: combo))
        // A layer switch re-reads the bindings, not the press.
        rig.turn()
        rig.controller.reloadShortcutsIfShown()
        rig.controller.currentModel?.stayOpen()
        rig.controller.reloadShortcutsIfShown()
        #expect(rig.controller.currentModel?.lastAppCombo == combo)
        // A tap has no back form: the bound chord keeps it.
        let tap = KeyCombo.parse("option+option")
        #expect(tap?.isTap == true && JumpHold(pressed: tap).pressed == nil)
    }

    /// The chord reaches the panel only if the command runs its hook
    /// inside the press.
    @Test("the command opens it with the chord that ran it")
    func throughTheCommand() {
        let rig = Rig()
        defer { rig.end() }
        let core = rig.controller.core
        core.uiBridge.onKiwihubShowLastApp = {
            [weak controller = rig.controller]
            in controller?.toggleLastApp()
        }
        core.keys.simulatingFire(of: KeyCombo.parse("option+tab")) {
            _ = core.execute("kiwihub.show_last_app")
        }
        #expect(rig.controller.currentModel?.release?.keys == .option)
    }

    /// Nothing is held after F5, a key sequence or the CLI.
    @Test("with nothing to hold it draws at once and stays open")
    func nothingToHold() {
        for combo in ["f5", ""] {
            let rig = Rig()
            defer { rig.end() }
            rig.held = []
            rig.press(combo)
            #expect(rig.alpha == 1 && rig.waits.isEmpty, "\(combo)")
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
        rig.settle()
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
        rig.settle()
        #expect(rig.picks.isEmpty && rig.controller.isOpen)
    }

    /// The app's one line no behavior suite reaches.
    @Test("Hyper's phases reach the panel")
    func wiring() throws {
        let app = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/AppDelegate+KiwiHub.swift"
                )
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(
            app.contains(
                "core.keys.onHyper={[weakjumpPanel]in"
                    + "jumpPanel?.noteHyper($0)}"
            )
        )
    }
}

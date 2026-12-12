import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// A cell plate's close and minimize buttons (#3854): where they
/// fit, what a click on them reaches, and that each presses the
/// real window's own button through the window actions' doors.
@Suite("Cell plate buttons (#3854)", .serialized)
@MainActor
struct CellPlateButtonsTests {
    private let icon = CGRect(x: 100, y: 60, width: 40, height: 40)

    @Test("the pair sits at macOS's place and size")
    func pairPlace() throws {
        let pair = try #require(
            CellPlateButtons.frame(
                on: CGSize(width: 232, height: 160),
                icon: icon
            )
        )
        #expect(pair == CGRect(x: 9, y: 9, width: 37, height: 14))
    }

    /// Ruling 3: the buttons go where they would not fit, about
    /// 60 pt of width, or would touch the icon.
    @Test("the pair goes where it would not fit or touch the icon")
    func pairHides() {
        let tall = CGSize(width: 60, height: 160)
        #expect(CellPlateButtons.frame(on: tall, icon: .zero) != nil)
        // The pair's 46 pt and the far inset: 55 pt is the edge.
        #expect(
            CellPlateButtons.frame(
                on: CGSize(width: 55, height: 160),
                icon: .zero
            ) != nil
        )
        #expect(
            CellPlateButtons.frame(
                on: CGSize(width: 54, height: 160),
                icon: .zero
            ) == nil
        )
        #expect(
            CellPlateButtons.frame(
                on: CGSize(width: 232, height: 31),
                icon: .zero
            ) == nil
        )
        // An icon within the gap of the pair takes it away.
        let near = CGRect(x: 49, y: 20, width: 20, height: 20)
        #expect(CellPlateButtons.frame(on: tall, icon: near) == nil)
        let clear = CGRect(x: 51, y: 28, width: 5, height: 5)
        #expect(CellPlateButtons.frame(on: tall, icon: clear) != nil)
    }

    @Test("a narrow plate drops the pair where its icon comes close")
    func narrowPlateLaysOut() {
        let shown = CellPlateView()
        shown.frame = CGRect(x: 0, y: 0, width: 60, height: 160)
        shown.layoutSubtreeIfNeeded()
        #expect(!shown.buttons.isHidden)
        // A square plate puts its icon up against the corner.
        let square = CellPlateView()
        square.frame = CGRect(x: 0, y: 0, width: 60, height: 60)
        square.layoutSubtreeIfNeeded()
        #expect(square.buttons.isHidden)
    }

    /// Only a button takes a click; the gap between them, and the
    /// rest of the plate, open the window as before.
    @Test("a click reaches a button only on the button")
    func hitTest() {
        let view = CellPlateView()
        view.frame = CGRect(x: 0, y: 0, width: 232, height: 160)
        view.layoutSubtreeIfNeeded()
        // `hitTest` takes its superview's points: unflipped, as the
        // panel's frame view is, so a point is given from the top.
        let hit = { (x: CGFloat, top: CGFloat) in
            view.hitTest(CGPoint(x: x, y: 160 - top))
        }
        #expect(hit(16, 16) === view.buttons)
        #expect(hit(39, 16) === view.buttons)
        #expect(hit(27.5, 16) === view)
        #expect(hit(20, 150) === view)
        #expect(view.buttons.button(at: CGPoint(x: 7, y: 7)) == .close)
        #expect(
            view.buttons.button(at: CGPoint(x: 30, y: 7)) == .minimize
        )
    }

    /// A pair the plate hid keeps its last frame; a click there
    /// opens the window, as the rest of the plate does.
    @Test("a hidden pair takes no click")
    func hiddenPairTakesNoClick() {
        let view = CellPlateView()
        view.frame = CGRect(x: 0, y: 0, width: 232, height: 160)
        view.layoutSubtreeIfNeeded()
        view.frame = CGRect(x: 0, y: 0, width: 50, height: 160)
        view.layoutSubtreeIfNeeded()
        #expect(view.buttons.isHidden)
        #expect(view.hitTest(CGPoint(x: 16, y: 144)) === view)
    }

    @Test("VoiceOver offers Close and Minimize on the plate")
    func voiceOverActions() {
        LocalizationManager.shared.select("en")
        let view = CellPlateView()
        var pressed: [CellPlateButtons.Button] = []
        view.onButton = { pressed.append($0) }
        let actions = view.accessibilityCustomActions() ?? []
        #expect(actions.map(\.name) == ["Close", "Minimize"])
        for action in actions { _ = action.handler?() }
        #expect(pressed == [.close, .minimize])
        // A click on a button reaches the plate's handler too.
        view.buttons.onPress(.minimize)
        #expect(pressed == [.close, .minimize, .minimize])
    }

    final class Log { var lines: [String] = [] }

    /// Window 1 of "Music" (pid 900 041), its AX element its own.
    private func seededCore(log: Log) -> (KiwiCore, AXUIElement) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-plate-btn-\(UUID())")
        )
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(1),
                    pid: 900_041,
                    appName: "Music",
                    title: "Liked Songs"
                )
            )
        )
        let element = AXUIElementCreateApplication(900_042)
        core.eventLoop.elements[900_041] = [WindowID(1): element]
        core.onLog = { log.lines.append($0) }
        return (core, element)
    }

    @Test("each button presses the window's own button")
    func pressesTheWindow() {
        let log = Log()
        let (core, element) = seededCore(log: log)
        var closed: [AXUIElement] = []
        var minimized: [AXUIElement] = []
        core.windowActions.close = { element, done in
            closed.append(element)
            done(true)
        }
        core.windowActions.minimize = { element, done in
            minimized.append(element)
            done(true)
        }
        core.plateOverlay.onButton(WindowID(1), .close)
        core.plateOverlay.onButton(WindowID(1), .minimize)
        #expect(closed.count == 1 && minimized.count == 1)
        #expect(closed.first.map { CFEqual($0, element) } == true)
        #expect(minimized.first.map { CFEqual($0, element) } == true)
        #expect(log.lines.isEmpty)
    }

    @Test("a press the app refuses is cued")
    func refusalCues() {
        let log = Log()
        let (core, _) = seededCore(log: log)
        core.windowActions.close = { $1(false) }
        core.windowActions.minimize = { $1(false) }
        core.plateOverlay.onButton(WindowID(1), .close)
        core.plateOverlay.onButton(WindowID(1), .minimize)
        #expect(
            log.lines == [
                "no enabled close button: w1",
                "no enabled minimize button: w1",
            ]
        )
    }

    /// KiwiDesk's own window is never pressed: its AX walk from a
    /// background queue deadlocks the main actor.
    @Test("a plate never presses KiwiDesk's own window")
    func ownWindowRefused() {
        let log = Log()
        let (core, element) = seededCore(log: log)
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(2),
                    pid: getpid(),
                    appName: "KiwiDesk",
                    title: "Settings"
                )
            )
        )
        core.eventLoop.elements[getpid()] = [WindowID(2): element]
        var presses = 0
        core.windowActions.close = { _, _ in presses += 1 }
        core.windowActions.minimize = { _, _ in presses += 1 }
        core.plateOverlay.onButton(WindowID(2), .close)
        core.plateOverlay.onButton(WindowID(2), .minimize)
        #expect(presses == 0)
        #expect(
            log.lines == [
                "plate close: w2 the window is one of KiwiDesk's own",
                "plate minimize: w2 the window is one of KiwiDesk's own",
            ]
        )
    }

    /// A plated window parks off screen; its refusal draws on the
    /// plate standing in its cell (#3814).
    @Test("a plated window's refusal pill draws on its plate")
    func pillOnThePlate() {
        let log = Log()
        let (core, _) = seededCore(log: log)
        let cell = CGRect(x: 600, y: 0, width: 300, height: 800)
        core.tiler.plateLedger.states[WindowID(1)] = .parked
        core.tiler.cellPlates[SpaceID(1)] = [WindowID(1): cell]
        #expect(core.refusalPillFrame(WindowID(1)) == cell)
    }
}

import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The shared key-panel layer: a pick's close arms the dismiss
/// distrust BEFORE `orderOut`, whose resign-key re-enters the
/// close (#952); a show keys the panel a turn later and never
/// activates.
@Suite("Key panel show and close")
@MainActor
struct PanelHandBackTests {
    @Test("the distrust is armed before the order-out")
    func distrustBeforeOrderOut() {
        let core = makeTestCore()
        let handBack = PanelHandBack(core: core)
        handBack.isAppActive = { true }
        let own = pid_t(ProcessInfo.processInfo.processIdentifier)
        var armedAtOrderOut: Bool?
        handBack.release(distrusting: true) {
            armedAtOrderOut = core.ignoredPanel.active.contains(own)
        }
        #expect(armedAtOrderOut == true)
    }

    @Test("a close that came first leaves the deferred key unsent")
    func closeBeforeKeyWins() {
        let handBack = PanelHandBack(core: makeTestCore())
        var keyed = 0
        handBack.orderFrontKey = { _ in keyed += 1 }
        var deferred: [() -> Void] = []
        handBack.nextTurn = { deferred.append($0) }
        let wanted = Flag()
        handBack.present(NSPanel()) { wanted.value }
        wanted.value = false
        deferred.forEach { $0() }
        #expect(keyed == 0)
    }

    /// The panel is keyed and nothing else: no activation, so no
    /// own window is raised and no distrust is left armed.
    @Test("present keys the panel and arms nothing")
    func presentOnlyKeys() {
        let core = makeTestCore()
        let handBack = PanelHandBack(core: core)
        var keyed: [NSWindow] = []
        handBack.orderFrontKey = { keyed.append($0) }
        var deferred: [() -> Void] = []
        handBack.nextTurn = { deferred.append($0) }
        let panel = NSPanel()
        handBack.present(panel)
        // Never in the opening turn, which a menu's close undoes.
        #expect(keyed.isEmpty)
        deferred.forEach { $0() }
        #expect(keyed.count == 1 && keyed.first === panel)
        #expect(core.ignoredPanel.active.isEmpty)
    }

    @Test("the key panel is non-activating")
    func panelsAreNonActivating() {
        let core = makeTestCore()
        let jump = JumpPanelController(core: core).makePanel()
        #expect(jump.styleMask.contains(.nonactivatingPanel))
        let picker = LookPickerController(core: core).makePanel()
        #expect(picker.styleMask.contains(.nonactivatingPanel))
        let overview = SpaceOverviewKeyPanel(.zero)
        #expect(overview.styleMask.contains(.nonactivatingPanel))
    }

    /// Core tells KiwiHub from a grown peek by this stamp, letting
    /// a side's own tap through only under KiwiHub (#1229).
    @Test("the key panel carries KiwiHub's identifier")
    func panelIsStamped() {
        let core = makeTestCore()
        let jump = JumpPanelController(core: core).makePanel()
        #expect(jump.identifier?.rawValue == KiwiHubSide.panelIdentifier)
    }

    /// A non-activating panel's app is not the one in the menu
    /// bar, so both hand their chords to KiwiDesk's main menu —
    /// ⌘W's Close (#1533) and the edit chords, one table.
    @Test("the key panel hands its chords to the main menu")
    func chordsReachTheMainMenu() throws {
        let root = SourceScan.repoRoot(from: #filePath)
        for path in [
            "Sources/KiwiDesk/Jump/JumpPanel.swift",
            "Sources/KiwiDesk/LookPicker/LookPickerPanel.swift",
            "Sources/KiwiDesk/SpaceOverview/SpaceOverviewPanel.swift",
            "Sources/KiwiDesk/Updates/UpdatePopupPanel.swift",
        ] {
            let source = SourceScan.stripComments(
                try String(
                    contentsOf: root.appendingPathComponent(path),
                    encoding: .utf8
                )
            ).replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: "\n", with: "")
            #expect(!source.isEmpty)
            #expect(
                source.contains(
                    "||MainMenu.performPanelChord(event)"
                ),
                "\(path)"
            )
            // The whole menu would hand ⌘Q to KiwiDesk's Quit.
            #expect(!source.contains("mainMenu"), "\(path)")
        }
    }

    /// The key panel opens through the one door (#2246 retired the
    /// second).
    @Test("the key panel presents through the hand-back")
    func panelsPresentThroughTheDoor() throws {
        let root = SourceScan.repoRoot(from: #filePath)
        for (path, panel) in [
            ("Jump/JumpPanelController+Release.swift", "panel"),
            ("LookPicker/LookPickerController.swift", "panel"),
            ("SpaceOverview/SpaceOverviewController.swift", "opening.keys"),
        ] {
            let raw = try String(
                contentsOf: root.appendingPathComponent(
                    "Sources/KiwiDesk/\(path)"
                ),
                encoding: .utf8
            )
            let source = SourceScan.stripComments(raw)
            #expect(!source.isEmpty)
            #expect(source.contains("handBack.present(\(panel))"), "\(path)")
            #expect(!source.contains("\(panel).orderFront"), "\(path)")
            #expect(!source.contains(".activate("), "\(path)")
            #expect(!source.contains("makeKeyAndOrderFront"), "\(path)")
        }
        let show = SourceScan.stripComments(
            try String(
                contentsOf: root.appendingPathComponent(
                    "Sources/KiwiDesk/Jump/JumpPanelController.swift"
                ),
                encoding: .utf8
            )
        )
        let popup = SourceScan.stripComments(
            try String(
                contentsOf: root.appendingPathComponent(
                    "Sources/KiwiDesk/Updates/UpdatePopupPanel.swift"
                ),
                encoding: .utf8
            )
        )
        #expect(popup.contains("door.present(panel)"))
        #expect(!popup.contains(".activate("))
        #expect(!popup.contains("makeKeyAndOrderFront"))
        let wiring = SourceScan.stripComments(
            try String(
                contentsOf: root.appendingPathComponent(
                    "Sources/KiwiDesk/AppDelegate.swift"
                ),
                encoding: .utf8
            )
        )
        #expect(
            wiring.contains(
                "statusItem.presentPopup = { popupKeys.present("
            )
        )
        #expect(show.contains("arrive(panel, model, presence)"))
        #expect(!show.contains(".activate("))
        #expect(!show.contains("makeKeyAndOrderFront"))
    }
}

@MainActor
private final class Flag {
    var value = true
}

import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The New Screen Setup window's admission, model, words and wiring
/// (#3648). The window is built and inspected, never shown.
@MainActor
@Suite("New Screen Setup window (#3648)", .serialized, .tags(.census))
struct NewScreenSetupWindowTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    private let left = Display(
        id: DisplayID(3),
        name: "DELL",
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )
    private let right = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 1920, y: 0, width: 1440, height: 900)
    )

    private func core(saving names: [String] = []) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3648-gui-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([left, right]))
        for name in names {
            core.execute("save_profile", args: [.string(name)])
        }
        return core
    }

    @Test("present shows the ask, and nothing under the tour")
    func presentObeysTheTour() throws {
        let core = try core()
        var shown: [NewScreenSetup] = []
        let ask = NewScreenSetup(
            screenCount: 2,
            suggested: nil,
            fingerprints: []
        )
        func present(_ announcing: Bool, tour: Bool) {
            NewScreenSetupWindow.present(
                ask,
                announcing: announcing,
                core: core,
                tourShowing: tour
            ) { window, _ in shown.append(window.ask) }
        }
        present(true, tour: true)
        #expect(shown.isEmpty)
        present(false, tour: false)
        #expect(shown.isEmpty)
        present(true, tour: false)
        #expect(shown == [ask])
    }

    /// The window's close, however it came, runs the closed hook
    /// the app hands an open Settings through.
    @Test("closing the window runs its closed hook")
    func closeRunsTheHook() throws {
        let core = try core()
        var closes = 0
        var window: NewScreenSetupWindow?
        NewScreenSetupWindow.present(
            NewScreenSetup(screenCount: 2, suggested: nil, fingerprints: []),
            announcing: true,
            core: core,
            tourShowing: false,
            show: { shown, _ in window = shown },
            closed: { closes += 1 }
        )
        let shown = try #require(window)
        #expect(closes == 0)
        shown.windowWillClose(
            Notification(name: NSWindow.willCloseNotification)
        )
        #expect(closes == 1)
    }

    /// A report for other screens, or one owing no ask, closes an
    /// open window; a re-report of the same screens keeps it.
    @Test("a report for other screens closes the window")
    func verdicts() {
        let open = ask(["A", "B"])
        func verdict(
            _ next: NewScreenSetup?,
            _ announcing: Bool,
            tour: Bool = false
        ) -> NewScreenSetupWindow.Verdict {
            NewScreenSetupWindow.verdict(
                open: open,
                ask: next,
                announcing: announcing,
                tourShowing: tour
            )
        }
        #expect(verdict(nil, false) == .close)
        #expect(verdict(ask(["B", "A"]), false) == .keep)
        #expect(verdict(ask(["A", "C"]), false) == .show)
        #expect(verdict(ask(["A", "C"]), true) == .show)
        #expect(verdict(ask(["A", "C"]), true, tour: true) == .close)
        #expect(
            NewScreenSetupWindow.verdict(
                open: nil,
                ask: nil,
                announcing: true,
                tourShowing: false
            ) == .keep
        )
    }

    private func ask(_ screens: [String]) -> NewScreenSetup {
        NewScreenSetup(
            screenCount: screens.count,
            suggested: nil,
            fingerprints: screens
        )
    }

    @Test("the window takes the update chrome, above the bars")
    func window() throws {
        LocalizationManager.shared.select("en")
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: nil,
                fingerprints: []
            ),
            core: try core(),
            close: {}
        )
        let window = NewScreenSetupWindow.makeWindow(model: model)
        #expect(window.level == BarPanel.aboveLevel)
        #expect(window.title == "New Screen Setup")
        #expect(window.styleMask.contains(.closable))
        #expect(!window.isReleasedWhenClosed)
    }

    @Test("the Standard preselected is its own pick, under New")
    func standardPreselectsNew() throws {
        let core = try core(saving: ["Desk", "Studio"])
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: nil,
                fingerprints: []
            ),
            core: core,
            close: {}
        )
        #expect(model.choice == .new)
        #expect(model.picked == nil)
        #expect(model.alwaysUseName == nil)
        #expect(model.profiles == ["Desk", "Studio"])
        model.pick("Studio")
        #expect(model.picked == "Studio")
        #expect(model.choice == .use)
    }

    @Test("a suggestion picks Use, and a badge swaps two numbers")
    func suggestionPicksUse() throws {
        let core = try core(saving: ["Desk"])
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: "Desk",
                fingerprints: []
            ),
            core: core,
            close: {}
        )
        #expect(model.choice == .use)
        let before = model.order.fingerprints
        model.setNumber(1, forScreenNumbered: 2)
        #expect(model.order.fingerprints == before.reversed())
        #expect(model.screens.map(\.number) == [1, 2])
    }

    @Test("Use answers through Core and closes")
    func useAnswers() throws {
        let core = try core(saving: ["Desk"])
        var closed = false
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: "Desk",
                fingerprints: []
            ),
            core: core,
            close: { closed = true }
        )
        model.alwaysUse = true
        model.primary()
        #expect(closed)
        #expect(core.profiles.defaultProfile(count: 2)?.name == "Desk")
    }

    @Test("a binding's ask never sets the default")
    func boundNeverDefaults() throws {
        let core = try core(saving: ["Couch"])
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: "Couch",
                boundDesktop: 3,
                fingerprints: []
            ),
            core: core,
            close: {}
        )
        #expect(model.isBound)
        model.alwaysUse = true
        model.primary()
        #expect(core.profiles.defaultProfile(count: 2) == nil)
    }

    @Test("Copy… asks a name before it answers")
    func copyAsksAName() throws {
        let core = try core(saving: ["Desk"])
        var closed = false
        let model = NewScreenSetupModel(
            ask: NewScreenSetup(
                screenCount: 2,
                suggested: "Desk",
                fingerprints: []
            ),
            core: core,
            close: { closed = true }
        )
        model.choose(.copy)
        model.primary()
        #expect(model.naming)
        #expect(!closed)
        model.newName = "Desk at home"
        model.confirmName()
        #expect(closed)
        #expect(core.profiles.currentName == "Desk at home")
    }

    @Test("the words take the count's form")
    func words() {
        LocalizationManager.shared.select("en")
        #expect(
            NewScreenSetupWords.alwaysUse("Desk", count: 2)
                == "Always use Desk for 2 screens"
        )
        #expect(
            NewScreenSetupWords.alwaysUse(nil, count: 1)
                == "Always use the new profile for 1 screen"
        )
        #expect(
            NewScreenSetupWords.headline(1)
                == "Choose the profile for this screen"
        )
        #expect(
            NewScreenSetupWords.status(
                NewScreenSetup(
                    screenCount: 2,
                    suggested: "Desk",
                    fingerprints: []
                ),
                change: nil
            ).hasSuffix("For now, they use Desk.")
        )
    }

    @Test("Core's hook reaches the present, and the old record goes")
    func wiring() throws {
        let delegate = try source("Sources/KiwiDesk/AppDelegate.swift")
        #expect(delegate.contains("wireNewScreenSetup()"))
        let wire = try source(
            "Sources/KiwiDesk/AppDelegate+NewScreenSetup.swift"
        )
        #expect(
            wire.contains(
                "AppDefaults.store.removeObject(forKey:"
                    + "NewScreenSetupWindow.retiredKey)"
            )
        )
        #expect(
            wire.contains("core.onNewScreenSetup={[weakself]ask,announcingin")
        )
        #expect(wire.contains("announcing:announcing,"))
        #expect(wire.contains("NewScreenSetupWindow.present("))
        #expect(
            wire.contains(
                "closed:{[weakself]in"
                    + "self?.dashboardIfCreated?.screensSettled()}"
            )
        )
        #expect(
            wire.contains(
                "tourShowing:self.onboardingWindow?.isVisible==true,"
            )
        )
        #expect(
            NewScreenSetupWindow.retiredKey
                == "standard_fallback.shown_counts"
        )
        let footer = try source(
            "Sources/KiwiDesk/NewScreenSetup/NewScreenSetupView.swift"
        )
        // Escape is Later; Return is bound to nothing.
        #expect(footer.contains(".keyboardShortcut(.cancelAction)"))
        #expect(!footer.contains(".defaultAction"))
    }

    /// Only the two screen-change doors ask; the re-choices after a
    /// profile edit, a delete or a restore stay on the plain
    /// `handleMonitorChange`.
    @Test("only the screen-change doors ask")
    func askingDoors() throws {
        let core = Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        var callers: [String] = []
        for file in try SourceScan.censusSources(under: core) {
            let text = try SourceScan.strippedSource(at: file)
                .filter { !$0.isWhitespace }
            let calls =
                text.components(separatedBy: "handleScreenChange(").count - 1
            let defs =
                text.components(separatedBy: "funchandleScreenChange(")
                .count - 1
            for _ in 0..<(calls - defs) {
                callers.append(file.lastPathComponent)
            }
        }
        #expect(
            callers.sorted() == [
                "KiwiCore+Events.swift", "KiwiCore+MonitorSettle.swift",
            ]
        )
    }

    private func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(path)
        ).filter { !$0.isWhitespace }
    }
}

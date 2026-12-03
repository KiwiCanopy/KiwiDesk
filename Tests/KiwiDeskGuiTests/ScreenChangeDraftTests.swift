import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An open Settings draft across a screen change: its pins are one
/// screen count's, so a clean draft re-reads them once Core reports
/// the change, and no pin of the old count reads as "waiting".
@Suite("The draft's pins follow a screen change", .serialized)
@MainActor
struct ScreenChangeDraftTests {
    private let a = Display(
        id: DisplayID(1),
        name: "A",
        frame: CGRect(x: 0, y: 0, width: 100, height: 100)
    )
    private let b = Display(
        id: DisplayID(2),
        name: "B",
        frame: CGRect(x: 100, y: 0, width: 100, height: 100)
    )
    private let oneOfOne = ScreenSlotKey(count: 1, number: 1)
    private let twoOfTwo = ScreenSlotKey(count: 2, number: 2)

    /// Screen A alone, Space "1" pinned to it, Settings open.
    private func makeModel() -> (KiwiCore, SettingsModel) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory.appendingPathComponent(
                    "kiwi-scrchg-\(UUID().uuidString)"
                )
        )
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(a)
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.ensureSpace("2")
        core.spacePins = ["1": a.fingerprint]
        let model = makeTestModel(core: core)
        model.reload()
        return (core, model)
    }

    /// Screen B joins; Core's settled choice pins "1" to it.
    private func connectB(_ core: KiwiCore) {
        core.state.workspaces.upsertDisplay(b)
        core.spacePins = ["1": b.fingerprint]
    }

    /// One main turn: the controller hands the event on a turn
    /// later, and the main queue runs in order.
    private func nextMainTurn() async {
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
    }

    @Test("the seed reads the one-screen pins")
    func seedIsOneScreen() {
        let (_, model) = makeModel()
        #expect(model.config.spacePins["1"] == oneOfOne)
    }

    @Test("a clean draft re-reads, and nothing waits")
    func cleanDraftReloads() {
        let (core, model) = makeModel()
        connectB(core)
        #expect(!model.waitingPins.isEmpty)
        model.screensSettled()
        #expect(model.config.spacePins["1"] == twoOfTwo)
        #expect(model.waitingPins.isEmpty)
        #expect(model.pin(of: "1") == b.fingerprint)
        #expect(!model.isDirty)
    }

    @Test("an edited draft keeps its edits")
    func dirtyDraftKeepsItsEdits() {
        let (core, model) = makeModel()
        model.place("2", .screen(a.fingerprint))
        let edited = model.config
        connectB(core)
        model.screensSettled()
        #expect(model.config == edited)
        #expect(model.isDirty)
    }

    @Test("the controller hands Core's change to the draft")
    func controllerIsWired() async {
        let (core, model) = makeModel()
        let controller = SettingsWindowController(model: model)
        connectB(core)
        core.emitMonitorChange()
        await nextMainTurn()
        #expect(model.config.spacePins["1"] == twoOfTwo)
        withExtendedLifetime(controller) {}
    }
}

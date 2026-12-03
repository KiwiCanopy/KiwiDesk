import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An open Settings draft across a screen change: its pins are one
/// screen count's, so a settled change re-reads them, and no pin of
/// the old count reads as "waiting for a screen".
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

    private let one = ScreenSlotKey(count: 1, number: 1)
    private let twoOfTwo = ScreenSlotKey(count: 2, number: 2)

    @Test("the seed reads the one-screen pins")
    func seedIsOneScreen() {
        let (_, model) = makeModel()
        #expect(model.config.spacePins["1"] == one)
    }

    @Test("a clean draft re-reads, and nothing waits")
    func cleanDraftReloads() {
        let (core, model) = makeModel()
        connectB(core)
        model.screensSettled()
        #expect(model.config.spacePins["1"] == twoOfTwo)
        #expect(model.waitingPins.isEmpty)
        #expect(model.screenRows.orphans.isEmpty)
        #expect(model.pin(of: "1") == b.fingerprint)
        #expect(!model.isDirty)
    }

    @Test("a dirty draft keeps its edit on the screen it names")
    func dirtyDraftCarriesEdits() {
        let (core, model) = makeModel()
        model.place("2", .screen(a.fingerprint))
        #expect(model.isDirty)
        connectB(core)
        model.screensSettled()
        #expect(model.cleanConfig.spacePins["1"] == twoOfTwo)
        #expect(model.config.spacePins["1"] == twoOfTwo)
        #expect(model.pin(of: "2") == a.fingerprint)
        #expect(model.waitingPins.isEmpty)
        #expect(model.isDirty)
    }

    @Test("a dirty draft's unpin stays unpinned")
    func dirtyUnpinCarries() {
        let (core, model) = makeModel()
        model.place("1", .auto)
        connectB(core)
        model.screensSettled()
        #expect(model.config.spacePins["1"] == nil)
        #expect(model.isDirty)
    }

    @Test("the same screens leave a dirty draft alone")
    func sameScreensKeepTheDraft() {
        let (_, model) = makeModel()
        model.place("2", .screen(a.fingerprint))
        let before = model.config
        model.screensSettled()
        #expect(model.config == before)
        #expect(model.isDirty)
    }

    /// The window controller hands Core's settled `monitor_change`
    /// to the model.
    @Test("the controller listens for the settled change")
    func controllerIsWired() throws {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/SettingsWindowController.swift"
            )
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.contains("event == .monitorChange"))
        #expect(source.contains("model.screensSettled()"))
    }
}

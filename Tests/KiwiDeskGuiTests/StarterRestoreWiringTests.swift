import Foundation
import Testing

/// The Built-in row's Restore reaches Core through its confirm
/// (#3754): the button parks the confirm, and the confirm's action
/// is the model's restore. Keyed on the use sites, comments
/// stripped, so a deleted button or a confirm that runs nothing
/// reds while every Core suite stays green.
@Suite("Starter restore wiring (#3754)")
struct StarterRestoreWiringTests {
    private func source(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
            .appendingPathComponent(path)
        return SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        ).filter { !$0.isWhitespace }
    }

    @Test("the Starter row draws the button and it parks the confirm")
    func rowParksTheConfirm() throws {
        let row = try source("Sections/ProfilesSection+BuiltIn.swift")
        #expect(!row.isEmpty)
        #expect(row.contains("restoreButton(starter.name)"))
        #expect(row.contains("model.confirmingStarterRestore(name)"))
    }

    @Test("the confirm's action is Core's restore of that file")
    func confirmRestores() throws {
        let model = try source("SettingsModel+StarterRestore.swift")
        #expect(!model.isEmpty)
        #expect(model.contains("kind:.restoreStarter"))
        #expect(model.contains("self?.restoreStarter(named:name)"))
        #expect(model.contains("trycore.restoreStarter(named:name)"))
    }
}

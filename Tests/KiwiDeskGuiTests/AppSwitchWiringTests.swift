import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The GUI's half of the app switches (#4366): the update row's own
/// answer, and the app delegate's wiring no fixture can build.
@Suite("App switch wiring (#4366)")
@MainActor
struct AppSwitchWiringTests {
    @Test("the update switch answers with what the channel kept")
    func autoInstallAnswer() {
        var stored = false
        let live = AutoInstallSetting(
            read: { (stored, nil) },
            write: { stored = $0 }
        )
        #expect(live.answer(setting: true) == .kept(true))
        #expect(stored)
        let stubborn = AutoInstallSetting(
            read: { (false, nil) },
            write: { _ in }
        )
        #expect(stubborn.answer(setting: true) == .kept(false))
        for (reason, answer) in [
            (AutoInstallSetting.Unavailable.noChannel, .unavailable),
            (.checksOff, .checksOff),
            (.managed(by: "Homebrew"), .managed(by: "Homebrew")),
        ] as [(AutoInstallSetting.Unavailable, AutoInstallAnswer)] {
            #expect(
                AutoInstallSetting.inert(reason).answer(setting: true)
                    == answer
            )
        }
    }

    private func source(_ name: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/\(name)")
        ).filter { !$0.isWhitespace }
    }

    /// Where a quit would ask, a command cannot: it refuses (#4365).
    @Test("quit_kiwidesk refuses where a quit would ask")
    func quitAsksOneQuestion() throws {
        let verbs = try source("AppDelegate+OpenVerbs.swift")
        #expect(
            verbs.contains(
                "ifdashboardIfCreated?.quitWouldAsk()==true{"
                    + "return.unsavedDraft}"
            )
        )
    }

    @Test("an open Settings hears each switch a verb turned")
    func openSettingsFollows() throws {
        let adopters = try source("AppDelegate+DashboardAdopters.swift")
        #expect(
            adopters.contains(
                "core.settingsLink.onAutoStartChanged={[weakself]in"
                    + "self?.dashboardIfCreated?.model.refreshAutoStart()}"
            )
        )
        #expect(
            adopters.contains(
                "core.settingsLink.onSyncChoiceChanged={[weakself]in"
                    + "self?.dashboardIfCreated?.syncChoiceChanged()}"
            )
        )
        #expect(
            adopters.contains(
                "core.settingsLink.classifyShortcuts={"
                    + "KeybindingImportClassifier.classifyForAdoption(&$0)}"
            )
        )
        #expect(
            adopters.contains(
                "core.settingsLink.onConfigAdopted={[weakself]droppedin"
                    + "self?.dashboardIfCreated?.model.showAdopted(dropped)}"
            )
        )
        #expect(
            adopters.contains(
                "core.settingsLink.onPalettesChanged={[weakself]in"
                    + "self?.dashboardIfCreated?.model.refreshPalettes()}"
            )
        )
        let verbs = try source("AppDelegate+OpenVerbs.swift")
        #expect(verbs.contains("model.setAppearance(choice)"))
        // A verb's language retitles the window too.
        let delegate = try source("AppDelegate.swift")
        #expect(
            delegate.contains(
                "self?.installMainMenu()"
                    + "self?.dashboardIfCreated?.model.retitleWindow()"
            )
        )
    }
}

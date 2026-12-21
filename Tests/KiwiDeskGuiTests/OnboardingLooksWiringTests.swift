import Foundation
import Testing

/// The looks step's blocker and follow live in wiring the model
/// tests stub out (#1720): the draft read that greys the step, the
/// Settings re-read Core's `onLiveProfileWritten` reaches, and the reload
/// inside it. Each needle is keyed on its use site.
@Suite("Onboarding looks wiring (#1720)")
struct OnboardingLooksWiringTests {
    private func source(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/" + path)
        return SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
    }

    @Test("the step reads the Settings draft it must not overwrite")
    func draftIsRead() throws {
        let wiring = try source("AppDelegate+OnboardingLooks.swift")
        #expect(
            wiring.contains(
                "onboardingModel.settingsDraftPending = { [weak self] in\n"
                    + "            self?.dashboardIfCreated?.hasUnsavedDraft"
            )
        )
        let controller = try source(
            "Settings/SettingsWindowController.swift"
        )
        #expect(
            controller.contains(
                "var hasUnsavedDraft: Bool { model.isDirty && "
                    + "model.target == .live }"
            )
        )
    }

    /// Their defaults answer "no", so a dropped wire would fail every
    /// press or leave Revert greyed, unseen by the model's tests.
    @Test("the wallpaper button is wired to Core (#4115)")
    func wallpaperIsWired() throws {
        let wiring = try source("AppDelegate+OnboardingLooks.swift")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        for wire in [
            "onboardingModel.wallpaper.draw = { [weak self] look in "
                + "await self?.core.lookWithOwnWallpaper(look) }",
            "onboardingModel.wallpaper.isShown = { [weak self] in "
                + "self?.core.showsLiveWallpaper() ?? false }",
            "onboardingModel.revertReturnsWallpaper = { [weak self] "
                + "baseline in "
                + "self?.core.revertReturnsWallpaper(baseline) ?? false }",
            "onboardingModel.wallpaperReplaced = { [weak self] baseline "
                + "in self?.core.hasReplacedWallpaper(of: baseline) "
                + "?? false }",
            "wireOnboardingWallpaper() }",
        ] {
            #expect(wiring.contains(wire), Comment(rawValue: wire))
        }
        // The reread that sees a wallpaper changed by hand (#4125).
        let step = try source("Onboarding/OnboardingLooksStep.swift")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // Another step may have been up when the window became key.
        #expect(step.contains(".onAppear { model.refreshLooks() }"))
        #expect(
            step.contains(
                "for: NSWindow.didBecomeKeyNotification ) ) { _ in "
                    + "model.refreshLooks() }"
            )
        )
    }

    @Test("every paint re-reads a clean Settings draft")
    func paintFollowsIntoSettings() throws {
        let delegate = try source("AppDelegate+DashboardAdopters.swift")
        #expect(
            delegate.contains(
                "core.onLiveProfileWritten = { [weak self] "
                    + "edit, persisted in\n"
                    + "            self?.dashboardIfCreated?.adoptLiveWrite(\n"
                    + "                edit,\n"
                    + "                persisted: persisted"
            )
        )
        let model = try source("Settings/SettingsModel+LiveWrite.swift")
        #expect(
            model.contains(
                "guard isDirty else {\n            reload()"
            )
        )
    }
}

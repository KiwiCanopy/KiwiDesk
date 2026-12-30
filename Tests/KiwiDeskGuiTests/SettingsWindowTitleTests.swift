import AppKit
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Settings window is titled after the area it shows (#2059
/// ruling): an area's destination label, "Settings" on Simple, no
/// app name; only area navigation and the root move it (#4152).
@Suite("Settings window title (#2059)", .serialized)
@MainActor
struct SettingsWindowTitleTests {
    @Test("Simple is Settings; an area is its destination label")
    func titleIsTheAreaLabel() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        #expect(SettingsWindowTitle.of(nil) == "Settings")
        for destination in SettingsDestination.allCases {
            let title = SettingsWindowTitle.of(destination)
            #expect(title == destination.title)
            #expect(!title.contains("KiwiDesk"))
        }
    }

    @Test("The window follows area navigation and nothing else")
    func windowFollowsTheDestination() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        let model = makeTestModel()
        model.show(.advanced, arrival: .still)
        model.navigate(to: .spaces)
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        SettingsWindowTitle.follow(model, in: window)
        #expect(window.title == SettingsDestination.spaces.title)

        model.navigate(to: .shortcuts)
        let shortcuts = SettingsDestination.shortcuts.title
        #expect(window.title == shortcuts)

        // A detail-panel selection and a search reveal request
        // move no area.
        model.nav.shortcutsLayer = "other"
        model.nav.layoutModeTab = .bsp
        model.nav.pendingReveal = SettingsAnchor(
            destination: .general
        )
        #expect(window.title == shortcuts)

        model.pickRoot(.simple)
        #expect(window.title == "Settings")
        model.pickRoot(.advanced)
        #expect(window.title == shortcuts)
    }

    @Test("A language change re-titles the shown area")
    func languageChangeRetitles() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        let model = makeTestModel()
        model.navigate(to: .general)
        var titles: [String] = []
        model.onWindowTitle = { titles.append($0) }
        model.setLanguage("de")
        model.retitleWindow()
        #expect(titles.count == 2)
        #expect(titles.last == SettingsDestination.general.title)
        #expect(titles.last != titles.first)
    }
}

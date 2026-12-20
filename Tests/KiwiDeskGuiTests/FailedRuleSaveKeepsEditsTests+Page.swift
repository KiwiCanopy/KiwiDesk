import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Which page a refused rule write leaves the kept edits on (#4071).
extension FailedRuleSaveKeepsEditsTests {
    /// The current Desktop is bound to "Bound", and Work was loaded by
    /// hand: any config load in the Save would load "Bound".
    @Test("a refused Save loads no bound profile under the page")
    func noBoundProfileLoads() throws {
        let model = try makeModel()
        let core = model.core
        // Other screens of the same count: it fits, and loading Work
        // takes nothing from it.
        try core.profiles.write(
            Profile(
                name: "Bound",
                monitorSets: [MonitorSet(monitors: ["B:100x100"])],
                spaces: Self.spaces,
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        let desktop = DesktopSnapshot(
            authority: 1,
            mainUUID: "UUID-A",
            mainCurrentSpace: 11,
            currentSpaces: ["UUID-A": 11],
            spaces: [
                NativeSpace(id: 11, displayUUID: "UUID-A", isCurrent: true)
            ]
        )
        core.desktopMemory.readDesktops = { desktop }
        let key = try #require(desktop.keys(of: 11).first)
        try core.guiConfigStore.saveBindings([
            key: DesktopBinding(profile: "Bound", desktop: 1)
        ])
        // The control: a config load does load it.
        core.loadConfig()
        try #require(core.profiles.currentName == "Bound")
        _ = core.execute("load_profile", args: [.string("Work")])
        try #require(core.profiles.currentName == "Work")
        model.reload()
        edit(model)
        _ = try stampNewer(model)

        model.updateActiveProfile()

        #expect(core.profiles.currentName == "Work")
        #expect(!model.pageMoved)
        expectKept(model)
    }

    /// Save as New makes its own profile current, so the kept rules
    /// name a page that is gone and the next Save refuses.
    @Test("rules kept past a Save as New refuse the next Save")
    func savedAsNewRefuses() throws {
        let model = try makeModel()
        edit(model)
        let old = try stampNewer(model)

        model.saveAsNewProfile(named: "Fresh")

        #expect(model.core.profiles.currentName == "Fresh")
        #expect(model.pageMoved)
        #expect(model.config.appRules["mail"] == SpaceID("2"))
        let before = try model.core.profiles.read(name: "Fresh").appRules
        try old.write(to: model.core.profiles.fileURL(name: "Home"))

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(
            try model.core.profiles.read(name: "Fresh").appRules == before
        )
        #expect(
            model.core.guiConfigStore.load()?.appRules["mail"]
                == SpaceID("1")
        )
    }
}

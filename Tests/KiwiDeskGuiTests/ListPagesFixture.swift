import CoreGraphics
import Foundation

@testable import KiwiDesk
@testable import KiwiDeskCore

/// App Rules, Profiles, General, AI and Mac Checklist at their
/// fullest, mounted as Settings mounts them (#4152 ▸ lane 8d).
@MainActor
enum ListPagesFixture {
    static let mail = "com.apple.mail"
    static let longSpace = "Communication and planning"
    /// Past the pop-up's room, so it has to be shortened (#4277).
    static let folderName =
        "KiwiDesk settings shared between studio, office and family home"

    /// Three saved profiles, one differing from a shared rule, so every
    /// rule row offers its profile button and one of them warns.
    static func rules() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = ["1", "2", SpaceID(longSpace)]
        config.appRules = [mail: "1", "com.apple.music": "2"]
        config.titledAppRules = [
            SpaceRuleRow(app: mail, fragment: "Quarterly report draft").key:
                SpaceID(longSpace)
        ]
        config.floatRules = [
            "com.apple.calculator",
            "com.apple.finder:Quarterly report draft, final version",
        ]
        config.tileRules = ["com.apple.systempreferences"]
        try core.guiConfigStore.save(config)
        var home = profile("Laptop at home")
        home.appRules = AppRuleOverride(rules: [mail: "2"])
        try core.profiles.save(profile("Workstation"))
        try core.profiles.write(home)
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private static func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: ["1", "2", SpaceID(longSpace)],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    /// Profiles with two setups each, a loaded one with every badge, a
    /// dormant one, a bound Desktop off the main screen, a Desktop gone,
    /// and remembered setups of three screens.
    static func profiles() -> SettingsModel {
        let model = makeTestModel()
        let laptop = "Built-in Retina Display:1728x1117"
        let desk = [
            laptop, "LG UltraFine Ergo Display:3840x2160",
            "Studio Display:2560x1440",
        ]
        model.guiManaged = true
        model.profiles.connectedScreenCount = 1
        model.profiles.summaries = [
            summary("Writing at the desk", [1, 3], [[laptop], desk]),
            summary("Reading corner", [1, 3], [[laptop], desk], [3]),
            summary("Travel", [], []),
            summary("Studio", [3], [desk, [laptop], [laptop, desk[1]]]),
        ]
        model.activeProfile = "Writing at the desk"
        model.lookReachStored = ["Writing at the desk": false]
        model.profiles.knownSetups = [desk, [laptop]].map {
            KnownMonitorSet(
                monitors: $0,
                profile: "Writing at the desk",
                isConnected: $0.count == 1,
                isProfilesLast: false,
                takesArrangement: false
            )
        }
        let live = DesktopBindingFixture.live
        model.desktops.main = [1]
        model.desktops.keys = [1: live, 2: DesktopBindingFixture.gone]
        model.desktops.presentKeys = [live, DesktopBindingFixture.gone]
        model.desktops.screens = [
            live: "Built-in Retina Display",
            DesktopBindingFixture.gone: "LG UltraFine Ergo Display (Left)",
        ]
        model.desktops.currentKey = live
        return model
    }

    static func summary(
        _ name: String,
        _ counts: Set<Int>,
        _ sets: [[String]],
        _ defaults: Set<Int>? = nil
    ) -> ProfileSummary {
        ProfileSummary(
            name: name,
            profileID: .legacy(name: name),
            counts: counts,
            sets: sets,
            isDormant: sets.isEmpty,
            defaultCounts: defaults ?? counts,
            matchesLive: true,
            matchesConnectedCount: true,
            spaceCount: 12,
            shortcutOverrideCount: 3,
            isBuiltIn: false
        )
    }

    /// The Settings page's own model, following a long-named folder.
    static func general() throws -> SettingsModel {
        let model = makeTestModel()
        model.guiManaged = true
        let folder =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-list-\(UUID().uuidString)")
            .appendingPathComponent(folderName)
        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        model.chooseSyncFolder(folder)
        return model
    }

    /// A laptop boxed in between two taller screens, so the checklist
    /// draws its offer.
    static func checklist() -> SettingsModel {
        let model = makeTestModel()
        model.refreshScreenOffer([
            ArrangedScreen(
                id: "lg",
                name: "LG UltraFine Ergo Display",
                frame: CGRect(x: -2560, y: -100, width: 2560, height: 1440),
                isMain: false
            ),
            ArrangedScreen(
                id: "laptop",
                name: "Built-in Retina Display",
                frame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
                isMain: true
            ),
            ArrangedScreen(
                id: "dell",
                name: "DELL U2720Q",
                frame: CGRect(x: 1728, y: -159, width: 2560, height: 1440),
                isMain: false
            ),
        ])
        return model
    }
}

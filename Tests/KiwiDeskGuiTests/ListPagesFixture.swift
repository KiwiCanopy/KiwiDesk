import AppKit
import SwiftUI

@testable import KiwiDesk
@testable import KiwiDeskCore

/// App Rules, Profiles, General, AI and Mac Checklist at their
/// fullest, mounted as Settings mounts them (#4152 ▸ lane 8d).
@MainActor
enum ListPagesFixture {
    /// The narrowest page column the goal leaves beside an
    /// always-visible scroll bar.
    static var column: CGFloat {
        SettingsShellWidth.goalColumn - LegacyScrollerGutter.width
    }

    static var interior: CGFloat {
        SettingsShellWidth.cardInterior(
            page: SettingsShellWidth.goalColumn
        )
    }

    static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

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
        _ sets: [[String]]
    ) -> ProfileSummary {
        ProfileSummary(
            name: name,
            profileID: .legacy(name: name),
            counts: counts,
            sets: sets,
            isDormant: sets.isEmpty,
            defaultCounts: counts,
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

    /// The scroll view's document once `page` has settled in a column
    /// `width` wide: a row too wide for the page widens it.
    static func document(
        _ page: some View,
        width: CGFloat = column
    ) -> CGSize {
        mounted(page, width: width) { view in
            vertical(in: view)?.documentView?.frame.size ?? .zero
        }
    }

    /// `page` mounted in a window and settled, handed to `read`.
    static func mounted<Read>(
        _ page: some View,
        width: CGFloat,
        _ read: (NSView) -> Read
    ) -> Read {
        let host = NSHostingController(
            rootView: page.frame(width: width, height: 900)
                .environmentObject(LocalizationManager.shared)
        )
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        settle(host.view)
        return read(host.view)
    }

    static func settle(_ view: NSView) {
        for _ in 0..<5 {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }

    static func settledDocument(_ view: NSView) -> CGSize {
        settle(view)
        return vertical(in: view)?.documentView?.frame.size ?? .zero
    }

    private static func vertical(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap(vertical(in:)).first
    }

    static func natural(_ view: some View) -> CGFloat {
        NSHostingView(
            rootView: view.environmentObject(LocalizationManager.shared)
        ).fittingSize.width
    }
}

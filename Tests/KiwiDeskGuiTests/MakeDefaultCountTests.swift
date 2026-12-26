import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Make Default on the Settings model sets this Mac's default for
/// the screen count its control names, never the connected count in
/// its place (#4088).
@MainActor
@Suite("Make Default sets the count it names (#4088)")
struct MakeDefaultCountTests {
    /// One screen connected; "Two" is saved for two screens, "One"
    /// for the connected one and is its default.
    private func seeded() throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        for (name, screens) in [("One", ["A"]), ("Two", ["B", "C"])] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [
                        MonitorSet(monitors: screens.map { "\($0):100x100" })
                    ],
                    spaces: ["1", "2"],
                    spaceModes: ["1": .bsp, "2": .bsp],
                    settings: TilingSettings()
                )
            )
        }
        core.loadConfig()
        try core.setDefaultProfile("One", count: 1)
        let model = makeTestModel(core: core)
        model.reload()
        try #require(model.profiles.connectedScreenCount == 1)
        return (model, core)
    }

    private func defaults(_ model: SettingsModel) -> [String: Set<Int>] {
        Dictionary(
            uniqueKeysWithValues: model.profiles.summaries.map {
                ($0.name, $0.defaultCounts)
            }
        )
    }

    @Test("a two-screen profile becomes the default for two screens")
    func setsTheNamedCount() throws {
        let (model, _) = try seeded()
        model.setDefaultProfile("Two", count: 2)
        #expect(defaults(model) == ["One": [1], "Two": [2]])
    }

    @Test("clearing a count leaves the profile's others")
    func clearsOneCount() throws {
        let (model, _) = try seeded()
        model.setDefaultProfile("One", count: 2)
        #expect(defaults(model) == ["One": [1, 2], "Two": []])
        model.setDefaultProfile(nil, count: 2)
        #expect(defaults(model) == ["One": [1], "Two": []])
        #expect(model.profileWarning == nil)
    }

    @Test("the Screens page's row sets and clears the connected count")
    func screensRowTakesTheConnectedCount() throws {
        let (model, _) = try seeded()
        model.setDefaultProfile("One", count: 2)
        model.setCountDefault("Two")
        #expect(defaults(model) == ["One": [2], "Two": [1]])
        model.setCountDefault(nil)
        #expect(defaults(model) == ["One": [2], "Two": []])
    }

    @Test(
        "a refused write warns, setting or clearing",
        arguments: ["Two", nil]
    )
    func refusedWriteWarns(_ name: String?) throws {
        let (model, core) = try seeded()
        let url = try #require(core.profiles.machine?.url)
        func lock(_ locked: Bool) throws {
            try FileManager.default.setAttributes(
                [.immutable: locked],
                ofItemAtPath: url.path
            )
        }
        try lock(true)
        defer { try? lock(false) }
        model.setDefaultProfile(name, count: 1)
        #expect(model.profileWarning != nil)
        #expect(defaults(model) == ["One": [1], "Two": []])
    }

    @Test("a refused change warns, is logged and changes nothing")
    func refusalWarns() throws {
        let (model, core) = try seeded()
        LocalizationManager.shared.select("en")
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        model.setDefaultProfile("Gone", count: 2)
        let warning = try #require(model.profileWarning)
        #expect(
            warning.hasPrefix("Changing the default profile failed: ")
        )
        #expect(logs.contains { $0.hasPrefix("default profile save failed") })
        #expect(defaults(model) == ["One": [1], "Two": []])
    }

    // MARK: - The entries

    private func summary(
        _ name: String,
        counts: Set<Int>,
        defaults: Set<Int> = []
    ) -> ProfileSummary {
        ProfileSummary(
            name: name,
            profileID: .legacy(name: name),
            counts: counts,
            sets: [],
            defaultCounts: defaults,
            matchesLive: false,
            matchesConnectedCount: false,
            spaceCount: 0,
            shortcutOverrideCount: 0,
            isBuiltIn: false
        )
    }

    @Test("every row offers each known count and the connected one, once")
    func entriesAreTheKnownCounts() {
        let own = summary("Own", counts: [4, 2], defaults: [2])
        let rows = [
            own, summary("Other", counts: [1, 2]), summary("New", counts: [0]),
        ]
        func all(_ row: ProfileSummary, _ connected: Int)
            -> [DefaultCountChoice]
        {
            DefaultCountChoice.all(for: row, among: rows, connected: connected)
        }
        for row in rows {
            #expect(all(row, 3).map(\.count) == [1, 2, 3, 4])
            // No screen connected adds no entry.
            #expect(all(row, 0).map(\.count) == [1, 2, 4])
        }
        #expect(all(own, 3).map(\.isInProfile) == [false, true, false, true])
        #expect(all(own, 3).map(\.isDefault) == [false, true, false, false])
        let alone = summary("Alone", counts: [2])
        #expect(
            DefaultCountChoice.all(for: alone, among: [alone], connected: 2)
                == [.init(count: 2, isInProfile: true, isDefault: false)]
        )
    }

    /// "3 screens (not in this profile yet)" picked, then two screens
    /// unplugged before any profile is saved for three.
    @Test("a default outlives its screens as an entry that clears it")
    func disconnectedDefaultStaysListed() throws {
        let (model, _) = try seeded()
        model.setDefaultProfile("Two", count: 3)
        for row in model.profiles.summaries {
            let choices = DefaultCountChoice.all(
                for: row,
                among: model.profiles.summaries,
                connected: model.profiles.connectedScreenCount
            )
            #expect(choices.map(\.count) == [1, 2, 3])
            let three = try #require(choices.first { $0.count == 3 })
            #expect(three.isDefault == (row.name == "Two"))
            #expect(!three.isInProfile)
        }
        model.setDefaultProfile(nil, count: 3)
        #expect(defaults(model) == ["One": [1], "Two": []])
    }

    @Test("the control stays until the profile is every count's default")
    func offersUntilAll() {
        func offers(_ defaults: Set<Int>) -> Bool {
            let row = summary("Row", counts: [1, 2], defaults: defaults)
            return DefaultCountChoice.offersOne(
                DefaultCountChoice.all(for: row, among: [row], connected: 1)
            )
        }
        #expect(offers([]))
        #expect(offers([1]))
        #expect(!offers([1, 2]))
        #expect(!DefaultCountChoice.offersOne([]))
    }

    @Test("an entry the profile has no setup for says so")
    func entryTitles() {
        LocalizationManager.shared.select("en")
        func title(_ count: Int, _ known: Bool) -> String {
            ProfilesSection.choiceTitle(
                .init(count: count, isInProfile: known, isDefault: false)
            )
        }
        #expect(title(1, true) == "1 screen")
        #expect(title(3, true) == "3 screens")
        #expect(title(1, false) == "1 screen (not in this profile yet)")
        #expect(title(3, false) == "3 screens (not in this profile yet)")
    }

    @Test("the badge names the counts it is the default for")
    func badgeNamesTheDefaults() throws {
        LocalizationManager.shared.select("en")
        let section = ProfilesSection(model: try seeded().0)
        #expect(section.defaultBadge([1]) == "default · screens: 1")
        #expect(section.defaultBadge([2, 1]) == "default · screens: 1, 2")
    }

    // MARK: - The row

    private func source(_ path: String) throws -> String {
        SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/Sections/" + path
                    ),
                encoding: .utf8
            )
        )
        .split(whereSeparator: \.isWhitespace)
        .joined()
    }

    @Test("the row draws the link for one count, the menu for more")
    func rowWiring() throws {
        let row = try source("ProfilesSection.swift")
        // Under the setups, at every width (#4152).
        #expect(
            row.contains(
                "screenSetupsLine(summary)makeDefaultControl(summary)}"
            )
        )
        #expect(
            row.contains(
                "ifsummary.isDefaultForAnyCount{BadgeChip(label:"
                    + "defaultBadge(summary.defaultCounts))}"
            )
        )
        let control =
            try source("ProfilesSection+MakeDefault.swift")
            + source("ProfilesSection+MakeDefaultMenu.swift")
        for needle in [
            "for:summary,among:model.profiles.summaries,"
                + "connected:model.profiles.connectedScreenCount)"
                + "ifDefaultCountChoice.offersOne(choices){"
                + "ifchoices.count==1{"
                + "makeDefaultLink(summary,count:choices[0].count)"
                + "}else{makeDefaultMenu(summary,choices:choices)}}",
            "model.setDefaultProfile(summary.name,count:count)"
                + "}label:{Text(makeDefaultTitle(count))",
            "ForEach(choices){choiceinToggle(Self.choiceTitle(choice),"
                + "isOn:Binding(get:{choice.isDefault},set:{onin"
                + "model.setDefaultProfile(on?summary.name:nil,"
                + "count:choice.count)",
            "label:{HStack(spacing:3){"
                + "Text(L(\"profiles.make_default.menu\",",
            ".accessibilityLabel(L(\"profiles.make_default.menu.ax\","
                + "\"Make“%1$@”thedefault\",summary.name))"
                + ".accessibilityValue(summary.isDefaultForAnyCount?"
                + "defaultBadge(summary.defaultCounts):\"\")",
        ] {
            #expect(control.contains(needle), Comment(rawValue: needle))
        }
    }
}

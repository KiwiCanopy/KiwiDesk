import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Profiles page for one profile across screen counts (#3644):
/// the count reads as a range, "Your profiles" lists the user's own
/// and a Built-in card one Starter row, and Which profile loads
/// names the Starter and the suggested arrangement. Locale pinned
/// per body (#740).
@MainActor
@Suite("Profiles page split and ranges (#3644)")
struct ProfilesPageSplitTests {
    private func pinEnglish() {
        LocalizationManager.shared.select("en")
    }

    private func summary(
        _ name: String,
        counts: Set<Int> = [1],
        builtIn: Bool = false,
        starterRow: Bool = false
    ) -> ProfileSummary {
        ProfileSummary(
            name: name,
            profileID: .legacy(name: name),
            counts: counts,
            sets: [],
            defaultCounts: [],
            matchesLive: false,
            matchesConnectedCount: true,
            spaceCount: 0,
            shortcutOverrideCount: 0,
            isBuiltIn: builtIn,
            isStarterRow: starterRow
        )
    }

    private func section() -> ProfilesSection {
        ProfilesSection(
            model: makeTestModel(
                core: makeTestCore(
                    configDirectory:
                        testTemporaryDirectory
                        .appendingPathComponent(
                            "kiwi-split-\(UUID().uuidString)"
                        )
                )
            )
        )
    }

    private func squashed(_ path: String) throws -> String {
        SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/" + path
                    ),
                encoding: .utf8
            )
        )
        .split(whereSeparator: \.isWhitespace)
        .joined()
    }

    @Test("a profile's screen counts read as a range")
    func rangePhrase() {
        pinEnglish()
        #expect(screensRangePhrase([2]) == "2 screens")
        #expect(screensRangePhrase([1]) == "1 screen")
        #expect(screensRangePhrase([1, 2]) == "1–2 screens")
        #expect(screensRangePhrase([1, 3]) == "1 or 3 screens")
        #expect(screensRangePhrase([1, 2, 4]) == "1–2 or 4 screens")
        #expect(screensRangePhrase([1, 3, 5]) == "1, 3 or 5 screens")
        #expect(screensRangePhrase([]) == "0 screens")
        #expect(screenCountDigits([1, 2]) == "1–2")
        #expect(screenCountDigits([1, 3]) == "1 or 3")
        // Past two runs the counters show the span (#3769).
        #expect(screenCountDigits([1, 3, 5]) == "1–5")
        #expect(screenCountDigits([2, 4, 6, 7]) == "2–7")
        #expect(screenCountDigits([1, 2, 4]) == "1–2 or 4")
        #expect(
            ProfileCounters.sentence(screens: [2, 4, 6, 7], spaces: 8)
                == "2, 4 or 6–7 screens · 8 Spaces"
        )
        #expect(
            ProfileCounters.sentence(screens: [1, 2], spaces: 6)
                == "1–2 screens · 6 Spaces"
        )
    }

    @Test("runs group consecutive counts")
    func runs() {
        #expect(ScreenCountRuns([3, 1, 2, 5]).runs == [1...3, 5...5])
        #expect(ScreenCountRuns([]).runs == [0...0])
    }

    /// Only the page partitions; the Starter keeps Load alone.
    @Test("own profiles and the one Starter row split the page")
    func split() {
        // Out of display order, a built-in not the row first.
        let all = [
            summary("Widescreen + 1", builtIn: true),
            summary("Travel", counts: [3]),
            summary("Laptop", builtIn: true, starterRow: true),
            summary("Desk"),
        ]
        #expect(
            ProfilesFamilyRows.ownProfiles(all).map(\.name)
                == ["Desk", "Travel"]
        )
        #expect(ProfilesFamilyRows.starterRow(all)?.name == "Laptop")
        let rows = ProfilesFamilyRows(
            profiles: all,
            mainDesktops: [],
            desktopKeys: [:],
            presentKeys: [],
            desktopScreens: [:],
            bindings: [:],
            connectedScreens: 1
        )
        #expect(
            rows.rows(for: .profiles(.starterLoad))
                == [ProfilesRowInstance.profile("Laptop")]
        )
        for family in [
            ProfilesKey.profilesLoad, .profilesDelete, .profilesRename,
            .isDefault,
            .profilesAddScreenSetup,
        ] {
            #expect(
                rows.rows(for: .profiles(family))
                    == ["Desk", "Travel"].map {
                        ProfilesRowInstance.profile($0)
                    },
                "\(family)"
            )
        }
    }

    @Test("the page reads its own half and mounts the Built-in card")
    func pageWiring() throws {
        let page = try squashed("Sections/ProfilesSection.swift")
        #expect(page.contains("profileSectionbuiltInSectionDesktopsGroup"))
        #expect(page.contains("ForEach(orderedSummaries)"))
        #expect(!page.contains("ForEach(model.profiles.summaries)"))
        #expect(
            page.contains(
                "iforderedSummaries.isEmpty&&model.profiles.broken.isEmpty"
            )
        )
        #expect(
            page.contains(
                "ProfilesFamilyRows.ownProfiles(model.profiles.summaries)"
            )
        )
        #expect(page.contains("in:orderedSummaries.map(\\.name)"))
        #expect(!page.contains("\"profiles.saved.empty\""))
        let card = try squashed("Sections/ProfilesSection+BuiltIn.swift")
        #expect(card.contains("ProfilesFamilyRows.starterRow("))
        #expect(card.contains("shownName:Self.starterName"))
        #expect(!card.contains("deleteButton("))
        #expect(!card.contains("renameButton("))
        #expect(!card.contains("makeDefaultControl("))
        #expect(!card.contains("screenSetupsLine("))
    }

    /// The refresh marks the one Starter row Core names, over the
    /// files it decoded once.
    @Test("the refresh marks exactly Core's Starter row")
    func refreshMarksTheRow() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-row-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        var written: [String: Profile] = [:]
        for (name, starter) in [("A", true), ("B", true), ("Mine", false)] {
            var profile = Profile(
                name: name,
                monitorSets: [
                    MonitorSet(monitors: ["\(name):1x1", "\(name)2:1x1"])
                ],
                spaceModes: ["1": .bsp],
                settings: TilingSettings(),
                savedAt: Date(timeIntervalSince1970: 1_780_000_000)
            )
            profile.isStarterSetup = starter
            written[name] = try core.profiles.write(profile)
        }
        // B, not the first by name: this Mac last used it.
        core.profiles.recordLastUsed(try #require(written["B"]), count: 2)
        let model = makeTestModel(core: core)
        model.refreshProfiles()
        let rows = model.profiles.summaries.filter(\.isStarterRow)
        #expect(rows.map(\.name) == ["B"])
        #expect(
            core.profiles.profileSplit(connected: 0).starter == "B"
        )
        #expect(
            ProfilesFamilyRows.ownProfiles(model.profiles.summaries)
                .map(\.name) == ["Mine"]
        )
    }

    /// KiwiHub's Profile line takes Core's one split.
    @Test("KiwiHub reads the own profiles and the Starter row")
    func kiwiHubWiring() throws {
        let source = SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Jump/JumpPanelController+View.swift"
                    ),
                encoding: .utf8
            )
        )
        .split(whereSeparator: \.isWhitespace).joined()
        #expect(source.contains("letsplit=profiles.profileSplit("))
        #expect(
            source.contains(
                "profiles:(profiles.currentName,split.own,split.starter,"
            )
        )
        #expect(!source.contains("profiles.list()"))
    }

    @Test("Which profile loads names the Starter and a suggestion")
    func verdictNames() {
        pinEnglish()
        let page = section()
        page.model.profiles.summaries = [
            summary("Desk"),
            summary("Laptop", builtIn: true, starterRow: true),
            summary("Widescreen + 1", builtIn: true),
        ]
        func says(_ verdict: ProfileVerdict) -> String {
            page.model.profileResolution = ProfileResolution(
                verdict: verdict,
                screens: 2
            )
            return page.verdictSentence
        }
        #expect(
            says(.suggested(name: "Desk"))
                == "Right now: 2 screens → Desk (a suggested "
                + "arrangement, until you choose one)."
        )
        #expect(
            says(.exactMonitors(name: "Laptop"))
                == "Right now: 2 screens → the Starter (it holds this "
                + "screen setup)."
        )
        #expect(says(.lastUsed(name: "Laptop")).contains("the Starter"))
        // Every Starter file reads so, not only the shown row.
        #expect(
            says(.lastUsed(name: "Widescreen + 1")).contains("the Starter")
        )
        #expect(
            says(.builtInStandard(name: StarterSetup.name, title: nil))
                == "Right now: 2 screens → the Starter (no profile of "
                + "yours holds this screen setup)."
        )
        #expect(says(.exactMonitors(name: "Desk")).contains("→ Desk ("))
    }

    @Test("the forget confirm says what the count keeps")
    func forgetLead() {
        pinEnglish()
        func set(last: Bool, takes: Bool) -> KnownMonitorSet {
            KnownMonitorSet(
                monitors: ["A:1x1", "B:1x1"],
                profile: "Desk",
                isConnected: false,
                isProfilesLast: last,
                takesArrangement: takes
            )
        }
        #expect(
            SettingsModel.forgetLead(set(last: false, takes: false))
                == "This setup leaves “Desk”. “Desk” keeps its Space "
                + "arrangement and per-screen bar edges for 2 screens "
                + "in its other setups. Desktops bound to this setup "
                + "lose that binding."
        )
        #expect(
            SettingsModel.forgetLead(set(last: false, takes: true))
                .hasPrefix(
                    "This is the last setup with 2 screens in “Desk”"
                )
        )
        #expect(
            SettingsModel.forgetLead(set(last: true, takes: false))
                == "This setup leaves “Desk”. Desktops bound to this "
                + "setup lose that binding."
        )
        #expect(
            SettingsModel.forgetLead(set(last: true, takes: true))
                == "This is the only setup in “Desk”, so its Space "
                + "arrangement and per-screen bar edges for 2 screens "
                + "go too. Desktops bound to this setup lose that "
                + "binding."
        )
    }
}

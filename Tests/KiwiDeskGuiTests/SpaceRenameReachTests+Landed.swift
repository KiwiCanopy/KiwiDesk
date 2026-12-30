import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save that landed the rules and gestures without the shortcuts
/// (#4435).
extension SpaceRenameReachTests {
    /// A second replay of the swap would trade the landed names back.
    @Test("rules that landed under swapped names list no rows (#4435)")
    func landedSwapListsNoRules() throws {
        let model = try makeModel(
            editing: "Home",
            rules: ["com.example.other": "1"]
        )
        model.renameSpace(from: "1", to: "spare")
        model.renameSpace(from: "5", to: "1")
        model.renameSpace(from: "spare", to: "5")
        let names = [SettingKey](repeating: .spaces(.spacesName), count: 2)
        let before = SettingsDiffRowSource.rows(for: model)
        #expect(before.map(\.key) == names, "\(before.map(\.label))")
        #expect(model.saveRuleReach() == .landed)
        model.adoptRuleHalf()
        let after = SettingsDiffRowSource.rows(for: model)
        #expect(after.map(\.key) == names, "\(after.map(\.label))")
    }

    /// A gesture map read against the old base stays unadopted, and the
    /// files have its new names all the same.
    @Test("a landed gesture beside a staged base switch lists no row")
    func landedGestureUnderAStagedBase() throws {
        let model = try makeModel(editing: "Home")
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.shortcutBase = .hyper
        let before = SettingsDiffRowSource.rows(for: model).map(\.key)
        #expect(before.contains(.spaces(.spacesName)))
        #expect(model.saveRuleReach() == .landed)
        model.adoptRuleHalf()
        #expect(SettingsDiffRowSource.rows(for: model).map(\.key) == before)
    }

    /// What landed has the new name in the files and no record.
    @Test("theirs for the Space list takes landed names back too")
    func theirsAfterALanding() throws {
        let model = try makeModel(editing: "Home")
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(model.saveRuleReach() == .landed)
        model.adoptRuleHalf()
        #expect(model.renameSpace(from: "Five", to: "Six"))
        model.takeTheirs(.spaces(.spaceList))
        #expect(model.config.spaces == ["1", "5"])
        let texts = RenameRecord.texts(model.config).values
        #expect(Set(texts) == ["5", Self.focus("5")])
    }

    private enum Family: CaseIterable {
        case appRule, titledRule, gesture, shortcut

        init(_ family: RenameRecord.Place.Family) {
            switch family {
            case .appRule: self = .appRule
            case .titledRule: self = .titledRule
            case .gesture: self = .gesture
            case .shortcut: self = .shortcut
            }
        }

        var place: RenameRecord.Place.Family {
            switch self {
            case .appRule: .appRule
            case .titledRule: .titledRule
            case .gesture: .gesture
            case .shortcut: .shortcut
            }
        }
    }

    /// Three places split a rename at what a Save can land alone: the
    /// record, the page's replay and the files'.
    @Test("each family follows its half of the renames in all three")
    func halvesAgree() throws {
        let model = try makeModel()
        let names = PageRenames(spaces: ["5": "Keys"])
        let rules = PageRenames(spaces: ["5": "Rules"])
        var files = try #require(model.layeredReach)
        files.carryRenames(
            names,
            rules: rules,
            editing: "Work",
            isLoaded: true
        )
        let page = RenameRecord.texts(
            model.config.replaying(names, rules: rules)
        )
        let key = model.gestureReachKey(Self.click)
        var record = RenameRecord()
        record.keyHalf.touchedSpaces = ["5"]
        for family in Family.allCases {
            let isKey = !record.half(.init(family.place, "")).isEmpty
            let name = isKey ? "Keys" : "Rules"
            let stored: String?
            switch family {
            case .appRule:
                stored = files.appRules.resolved(Self.app, for: "Work")?.raw
            case .titledRule:
                stored =
                    files.titledAppRules
                    .resolved(Self.titled, for: "Work")?.raw
            case .gesture:
                stored =
                    files.gestures.resolved(key, for: "Work")?
                    .luaBodies.first
            case .shortcut:
                stored = files.keyLayers.rows(for: "Work").first?.binding.lua
            }
            let text = try #require(stored, "\(family)")
            #expect(text.contains(name), "\(family)")
            let paged = page.filter { Family($0.key.family) == family }
            #expect(!paged.isEmpty, "\(family)")
            #expect(paged.values.allSatisfy { $0.contains(name) }, "\(family)")
        }
    }
}

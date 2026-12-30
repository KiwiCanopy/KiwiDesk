import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What else the draft does to a renamed entry before it is saved.
extension SpaceRenameReachTests {
    /// The trash no longer asks, since the entry is this page's alone.
    @Test("the trash of a renamed entry leaves the holder's", arguments: 0..<4)
    func trashAfterRename(_ entry: Int) throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        switch entry {
        case 0:
            model.removeSpaceRule(
                SpaceRuleRow(app: Self.app, fragment: nil),
                .everywhere
            )
        case 1:
            model.removeSpaceRule(
                SpaceRuleRow(app: Self.app, fragment: "Work"),
                .everywhere
            )
        case 2:
            let row = try #require(model.config.layers[0].bindings.first)
            #expect(model.keyRemovalReach(row) == nil)
            model.recordKeyRemoval(row, .everywhere)
            model.config.layers[0].bindings = []
        default:
            model.dropGesturePick(
                model.gestureReachKey(Self.click),
                shared: false
            )
            model.config.gesture[KeyLayer.defaultName][Self.click] = nil
        }
        #expect(held(model, "Work")[entry] == nil)
        #expect(held(model, "Home") == all("5"))
        model.updateActiveProfile()
        #expect(held(model, "Work")[entry] == nil)
        #expect(held(model, "Home") == all("5"))
    }

    @Test("a trash of an entry the rename left shared goes everywhere")
    func trashOfASharedOne() throws {
        let model = try makeModel(home: ["1"])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.removeSpaceRule(
            SpaceRuleRow(app: Self.app, fragment: nil),
            .everywhere
        )
        #expect(held(model, "Home").first == .some(nil))
    }

    @Test("a Space the draft added and renamed leaves the holder's")
    func addedThenRenamed() throws {
        let model = try makeModel(work: ["1"])
        model.config.spaces.append("5")
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(held(model, "Work") == all("Five"))
        #expect(held(model, "Home") == all("5"))
    }

    @Test("a second Space renamed onto the freed name keeps the first's")
    func ontoAFreedName() throws {
        let model = try makeModel(work: ["1", "5", "6"])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.removeSpace("Five")
        #expect(model.renameSpace(from: "6", to: "Five"))
        #expect(held(model, "Work") == all("Five"))
        #expect(held(model, "Home") == all("5"))
        model.saveAsNewProfile(named: "Copy")
        #expect(held(model, "Copy") == all("Five"))
        #expect(held(model, "Work") == all("5"))
    }

    @Test("a rule half put back after a failed Save keeps its renames")
    func heldRuleHalf() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        let half = model.heldRuleHalf
        model.reload()
        #expect(model.pageRenames.isEmpty)
        model.restoreRuleHalf(half)
        #expect(held(model, "Work") == all("Five"))
        #expect(held(model, "Home") == all("5"))
    }

    /// A stored page's shortcuts wait where its own write failed.
    @Test("a rule half that landed leaves the shortcuts their renames")
    func adoptedRuleHalf() throws {
        let model = try makeModel(editing: "Home")
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(model.saveRuleReach() == .landed)
        model.adoptRuleHalf()
        #expect(held(model, "Home") == all("Five"))
        #expect(held(model, "Work") == all("5"))
        model.saveEditedProfile()
        #expect(held(model, "Home") == all("Five"))
        #expect(held(model, "Work") == all("5"))
    }

    @Test("an entry put back and renamed again leaves the holder's")
    func renamedAgainAfterARevert() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config = model.cleanConfig
        #expect(model.renameSpace(from: "5", to: "Six"))
        #expect(held(model, "Work") == all("Six"))
        #expect(held(model, "Home") == all("5"))
    }

    /// Told entry by entry: names in between, a name shared by two old
    /// ones, and one that had the new name all along.
    @Test(
        "Save as new profile takes each entry's own name back",
        arguments: ["twice", "there and back", "onto one", "beside"]
    )
    func copyTakesEachBack(_ what: String) throws {
        let others: [String: SpaceID] = [
            "com.example.six": "6", "com.example.five": "Five",
        ]
        let model = try makeModel(work: ["1", "5", "6"], rules: others)
        #expect(model.renameSpace(from: "5", to: "Five"))
        var (first, second) = ("Five", "6")
        switch what {
        case "twice":
            #expect(model.renameSpace(from: "Five", to: "V"))
            first = "V"
        case "there and back":
            #expect(model.renameSpace(from: "Five", to: "5"))
            first = "5"
        case "onto one":
            model.config.removeSpace("Five")
            #expect(model.renameSpace(from: "6", to: "Five"))
            second = "Five"
        default: break
        }
        model.saveAsNewProfile(named: "Copy")
        #expect(held(model, "Copy") == all(first))
        #expect(held(model, "Work") == all("5"))
        #expect(held(model, "Home") == all("5"))
        let rules = try #require(model.encodedReach?.appRules)
        #expect(rules.resolved("com.example.six", for: "Copy")?.raw == second)
        for name in ["Work", "Home"] {
            for (app, space) in others {
                #expect(rules.resolved(app, for: name) == space, "\(name)")
            }
        }
    }

    /// The rename took the deleted Space's shortcut off the page.
    @Test("Save as new profile leaves the pushed out shortcut")
    func copyKeepsThePushedOutRow() throws {
        let leftover = KeyBinding(
            combo: "ctrl+alt+f",
            lua: Self.focus("Five"),
            kind: .navigation
        )
        let model = try makeModel(
            work: ["1", "5", "Five"],
            home: ["1"],
            beside: [leftover]
        )
        model.config.removeSpace("Five")
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(model.config.layers[0].bindings.count == 1)
        model.saveAsNewProfile(named: "Copy")
        func chords(_ profile: String) -> [String] {
            (model.encodedReach?.keyLayers.rows(for: profile) ?? [])
                .filter { $0.binding.lua == Self.focus("Five") }
                .map(\.binding.combo)
        }
        #expect(chords("Work") == ["ctrl+alt+f"])
        #expect(chords("Copy") == [Self.chord])
        #expect(held(model, "Work") == all("5"))
    }

    @Test("Save as new profile gives it a Space only the draft had")
    func copyOfAnAddedSpace() throws {
        let model = try makeModel(work: ["1"], home: ["1"])
        model.config.spaces.append("5")
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.settings.gapsGlobal.outer.top += 3
        model.saveAsNewProfile(named: "Copy")
        #expect(held(model, "Copy") == all("Five"))
        #expect(held(model, "Work") == all("5"))
    }

    /// The page's own profile keeps its Space; the new one has the
    /// renamed one.
    @Test(
        "Save as new profile gives the rename to the new one",
        arguments: [true, false]
    )
    func savedAsNew(_ isHeld: Bool) throws {
        let model = try makeModel(home: isHeld ? ["1", "5"] : ["1"])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.saveAsNewProfile(named: "Copy")
        #expect(model.activeProfile == "Copy")
        let copy = try model.core.profiles.read(name: "Copy")
        let work = try model.core.profiles.read(name: "Work")
        #expect(copy.spaces.contains("Five") && work.spaces.contains("5"))
        #expect(held(model, "Copy") == all("Five"))
        #expect(held(model, "Work") == all("5"))
        #expect(held(model, "Home") == all("5"))
        let shared = try #require(model.core.guiConfigStore.load())
        #expect(shared.appRules == [Self.app: "5"])
        #expect(shared.layers[0].bindings.map(\.lua) == [Self.focus("5")])
    }

    /// The switch reads the files, which have the old name still.
    @Test("a shortcut kept on its key through a base switch stays put")
    func baseSwitch() throws {
        let model = try makeModel()
        model.core.setAppWide(persisting: false) { $0.hyperKey = .capsLock }
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.setShortcutBase(.hyper)
        try #require(model.config.layers[0].bindings[0].combo != Self.chord)
        #expect(held(model, "Home")[2] == nil)
        model.config.layers[0].bindings[0].combo = Self.chord
        #expect(held(model, "Work")[2] == Self.focus("Five"))
        #expect(held(model, "Home")[2] == Self.focus("5"))
    }

    /// The import takes the re-keyed row off and brings the stored one.
    @Test("an import between an edit and a rename", arguments: [true, false])
    func importedThenRenamed(_ changesKey: Bool) throws {
        let model = try makeModel()
        if changesKey {
            model.config.layers[0].bindings[0].combo = "ctrl+alt+9"
        } else {
            model.config.layers[0].bindings[0].lua = Self.focus("1")
        }
        model.importShortcuts([
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(combo: Self.chord, lua: Self.focus("5"))
                ]
            )
        ])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.updateActiveProfile()
        #expect(held(model, "Work")[2] == Self.focus("Five"))
        #expect(held(model, "Home")[2] == Self.focus("5"))
    }
}

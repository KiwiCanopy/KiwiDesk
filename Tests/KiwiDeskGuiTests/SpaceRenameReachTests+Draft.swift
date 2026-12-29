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

    @Test("a rule half that landed leaves no rename behind")
    func adoptedRuleHalf() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.adoptRuleHalf()
        #expect(model.pageRenames.isEmpty)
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
}

import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A trashed rule added back in the same draft (#4419): as it was it is
/// the stored rule again, with another value a new one.
@Suite("a trashed rule added back", .serialized)
@MainActor
struct RuleAddedBackTests {
    private typealias Fixture = RuleMoveReachTests
    private static let key = Fixture.work.key

    private func held(
        _ model: SettingsModel,
        _ name: String
    ) -> SpaceID? {
        model.encodedReach?.titledAppRules.resolved(Self.key, for: name)
    }

    private func trash(
        _ model: SettingsModel,
        thenAdd value: SpaceID
    ) {
        model.removeSpaceRule(Fixture.work, .everywhere)
        model.config.titledAppRules[Self.key] = value
    }

    @Test("as it was, the profile that left it out still lacks it")
    func leftOutStaysOut() throws {
        let model = try Fixture.makeModel(homeLeavesOut: true)
        let clean = model.encodedReach
        trash(model, thenAdd: "1")
        #expect(model.encodedReach == clean)
        #expect(!model.isDirty)
        #expect(!model.copyWaitsOnReach)
        #expect(held(model, "Home") == nil)
    }

    @Test("this profile's own rule stays its own")
    func ownStaysOwn() throws {
        let model = try Fixture.makeModel()
        model.setAllProfiles(.titledSpace, Self.key, false)
        for name in ["Home", "Travel"] {
            model.setProfile(.titledSpace, Self.key, name, false)
        }
        model.config.titledAppRules[Self.key] = "2"
        model.updateActiveProfile()
        model.reload()
        let clean = model.encodedReach
        trash(model, thenAdd: "2")
        #expect(model.encodedReach == clean)
        #expect(!model.isDirty)
        #expect(held(model, "Home") == "1")
    }

    @Test("a bare Space rule is itself again")
    func bareRule() throws {
        let model = try Fixture.makeModel()
        model.config.appRules[Fixture.app] = "1"
        model.updateActiveProfile()
        model.reload()
        let clean = model.encodedReach
        model.removeSpaceRule(Fixture.bare, .everywhere)
        model.config.appRules[Fixture.app] = "1"
        #expect(model.encodedReach == clean)
        #expect(!model.isDirty)
    }

    /// A seed is stored as no entry, so its value is read under the base.
    @Test("a gesture is itself again, a seed too", arguments: [true, false])
    func gesture(isSeed: Bool) throws {
        let model = try Fixture.makeModel(homeLeavesOut: true)
        let seeds = GestureSeeds.seeds(
            on: model.config.shortcutBase,
            layer: KeyLayer.defaultName
        )
        let key = isSeed ? try #require(seeds.keys.min()) : Fixture.click
        let layer = KeyLayer.defaultName
        let opened = model.config.gesture
        let clean = model.encodedReach
        model.recordRemoval(.gesture, model.gestureReachKey(key), .everywhere)
        model.config.gesture[layer][key] = isSeed ? .unbound : nil
        #expect(model.encodedReach != clean)
        model.config.gesture = opened
        #expect(model.encodedReach == clean)
        #expect(!model.isDirty)
    }

    @Test("another value makes it a new rule, whichever came first")
    func anotherValue() throws {
        let model = try Fixture.makeModel(homeLeavesOut: true)
        let clean = model.encodedReach
        trash(model, thenAdd: "1")
        model.config.titledAppRules[Self.key] = "2"
        for name in ["Work", "Home", "Travel"] {
            #expect(held(model, name) == "2")
        }
        model.config.titledAppRules[Self.key] = "1"
        #expect(model.encodedReach == clean)
        #expect(!model.isDirty)
    }

    /// The trash was for this profile, so the others keep the old rule.
    @Test("a new value takes the trash at its own answer")
    func trashedHere() throws {
        let model = try Fixture.makeModel()
        model.removeSpaceRule(Fixture.work, .here)
        model.config.titledAppRules[Self.key] = "1"
        model.config.titledAppRules[Self.key] = "2"
        #expect(held(model, "Work") == "2")
        #expect(held(model, "Home") == "1")
        #expect(held(model, "Travel") == "1")
    }

    /// It is the stored rule again, so the second trash answers for it.
    @Test("trashed a second time, the last trash decides")
    func trashedAgain() throws {
        let model = try Fixture.makeModel()
        trash(model, thenAdd: "1")
        model.removeSpaceRule(Fixture.work, .here)
        #expect(held(model, "Work") == nil)
        #expect(held(model, "Home") == "1")
        #expect(held(model, "Travel") == "1")
    }

    /// The ticks came after the trash, so they decide.
    @Test("an unticked profile keeps its rule through a new value")
    func untickedAfterwards() throws {
        let model = try Fixture.makeModel()
        trash(model, thenAdd: "1")
        model.setAllProfiles(.titledSpace, Self.key, false)
        model.setProfile(.titledSpace, Self.key, "Travel", false)
        model.config.titledAppRules[Self.key] = "2"
        #expect(held(model, "Work") == "2")
        #expect(held(model, "Home") == "2")
        #expect(held(model, "Travel") == "1")
    }

    @Test("a tick alone makes it the stored rule for good")
    func tickedAfterwards() throws {
        let model = try Fixture.makeModel()
        model.removeSpaceRule(Fixture.work, .here)
        model.config.titledAppRules[Self.key] = "1"
        model.setProfile(.titledSpace, Self.key, "Travel", true)
        model.setProfile(.titledSpace, Self.key, "Travel", false)
        #expect(model.reachEdits.isEmpty)
        model.config.titledAppRules[Self.key] = "2"
        for name in ["Work", "Home", "Travel"] {
            #expect(held(model, name) == "2")
        }
    }

    @Test("renamed after that, it moves as the stored rule")
    func renamed() throws {
        let model = try Fixture.makeModel(homeLeavesOut: true)
        trash(model, thenAdd: "1")
        model.moveSpaceRule(from: Fixture.work, to: Fixture.job) {
            SpaceRuleEdit.setFragment("Job", of: Fixture.work, in: &$0)
        }
        let table = try #require(model.encodedReach?.titledAppRules)
        #expect(table.resolved(for: "Work") == [Fixture.job.key: "1"])
        #expect(table.resolved(for: "Travel") == [Fixture.job.key: "1"])
        #expect(table.resolved(for: "Home").isEmpty)
        #expect(model.reachEdits.removal[.titledSpace]?[Self.key] == nil)
    }

    /// The stored rule is the row that moved, whatever the value here.
    @Test("an equal rule on a moved one's key is new")
    func onAMovedKey() throws {
        let model = try Fixture.makeModel()
        model.moveSpaceRule(from: Fixture.work, to: Fixture.job) {
            SpaceRuleEdit.setFragment("Job", of: Fixture.work, in: &$0)
        }
        model.config.titledAppRules[Self.key] = "1"
        let row = ReachSubject(family: .titledSpace, key: Self.key)
        #expect(!model.isAgain(row))
        #expect(model.storedRule(of: row) == nil)
        #expect(model.isDirty)
    }
}

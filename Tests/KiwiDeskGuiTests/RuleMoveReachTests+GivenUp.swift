import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A rule the page has on the key a moved one gave up (#4419): the
/// draft's own, whatever the stored rule there was.
extension RuleMoveReachTests {
    /// The shared rule renamed for Work and Home, and a new one for
    /// Work on its old key.
    private func givenUp() throws -> SettingsModel {
        let model = try Self.makeModel()
        untickTravel(model, .titledSpace, Self.work.key)
        rename(model)
        model.config.titledAppRules[Self.work.key] = "2"
        return model
    }

    @Test("All profiles on a given-up key outlasts a tick taken back")
    func allProfilesOnAGivenUpKey() throws {
        let model = try givenUp()
        model.setAllProfiles(.titledSpace, Self.work.key, true)
        model.setProfile(.titledSpace, Self.work.key, "Travel", true)
        model.setProfile(.titledSpace, Self.work.key, "Travel", false)
        save(model)
        #expect(titled(model, "Home")[Self.work.key] == "2")
    }

    @Test("a rule for every profile stays so on a given-up key")
    func addedRuleMovedOntoIt() throws {
        let model = try Self.makeModel()
        untickTravel(model, .titledSpace, Self.work.key)
        rename(model)
        let third = SpaceRuleRow(app: Self.app, fragment: "Third")
        model.config.titledAppRules[third.key] = "2"
        #expect(model.titledSpaceReach(third.key)?.shared == true)
        rename(model, from: third, to: Self.work)
        #expect(model.titledSpaceReach(Self.work.key)?.shared == true)
        save(model)
        #expect(titled(model, "Home")[Self.work.key] == "2")
    }

    @Test("the trash of a new rule there leaves the unticked profile its own")
    func trashedNewRule() throws {
        let model = try givenUp()
        model.removeSpaceRule(Self.work, .everywhere)
        save(model)
        #expect(titled(model, "Work") == [Self.job.key: "1"])
        #expect(titled(model, "Travel") == [Self.work.key: "1"])
    }

    @Test("the trash of the moved rule still takes the stored one")
    func trashedMovedRule() throws {
        let model = try givenUp()
        model.removeSpaceRule(Self.job, .everywhere)
        save(model)
        #expect(titled(model, "Work") == [Self.work.key: "2"])
        #expect(titled(model, "Home").isEmpty)
        #expect(titled(model, "Travel") == [Self.work.key: "1"])
    }

    /// The other row holds the trashed one's stored key, for Work alone.
    @Test("a trash after a swap takes the row's stored rule")
    func swappedThenTrashed() throws {
        let model = try Self.makeModel()
        model.setAllProfiles(
            .gesture,
            model.gestureReachKey(Self.click),
            false
        )
        for name in ["Home", "Travel"] {
            model.setProfile(
                .gesture,
                model.gestureReachKey(Self.click),
                name,
                false
            )
        }
        #expect(model.rekeyGesture(Self.click, to: Self.third))
        #expect(model.rekeyGesture(Self.moved, to: Self.click))
        #expect(model.rekeyGesture(Self.third, to: Self.moved))
        // Now `two` sits on `click` for every profile.
        model.dropGesturePick(
            model.gestureReachKey(Self.click),
            shared: false
        )
        model.config.gesture[KeyLayer.defaultName][Self.click] = .unbound
        save(model)
        #expect(gesture(model, Self.moved, "Work") == Self.one)
        #expect(gesture(model, Self.click, "Work") == nil)
        for name in ["Home", "Travel"] {
            #expect(gesture(model, Self.moved, name) == nil, "\(name)")
            #expect(gesture(model, Self.click, name) == Self.one, "\(name)")
        }
    }
}

/// A gesture's keys are also a seed's, and the "Shortcuts use" switch
/// moves them.
extension RuleMoveReachTests {
    /// A row equal to its seed is stored as no entry, yet is a row.
    @Test("a gesture back on its seed's keys moves in the ticked alone")
    func backOntoTheSeed() throws {
        let model = try Self.makeModel()
        let seeds = GestureSeeds.seeds(
            on: model.config.shortcutBase,
            layer: KeyLayer.defaultName
        )
        let (seed, action) = try #require(
            seeds.first { $0.key.input == .rightClick }
                ?? seeds.min { $0.key < $1.key }
        )
        let other = GestureKey(seed.input, seed.chord.union(.command))
        var config = try #require(model.core.guiConfigStore.load())
        config.gesture[KeyLayer.defaultName][seed] = .unbound
        config.gesture[KeyLayer.defaultName][other] = .bound(action)
        try model.core.guiConfigStore.save(config)
        model.reload()
        untickTravel(model, .gesture, model.gestureReachKey(other))
        #expect(model.rekeyGesture(other, to: seed))
        save(model)
        #expect(gesture(model, seed, "Work") == action)
        #expect(gesture(model, seed, "Home") == action)
        #expect(gesture(model, other, "Travel") == action)
        #expect(gesture(model, seed, "Travel") == nil)
    }

    @Test("the switch to Hyper carries a moved gesture's ticks")
    func switchedBase() throws {
        let model = try Self.makeModel()
        let from = GestureKey(.wheelClick, [.control, .option, .shift])
        let to = GestureKey(.wheelClick, [.control, .option, .command])
        var config = try #require(model.core.guiConfigStore.load())
        config.shortcutBase = .standard
        config.gesture[KeyLayer.defaultName][from] = .bound(Self.one)
        try model.core.guiConfigStore.save(config)
        model.reload()
        untickTravel(model, .gesture, model.gestureReachKey(from))
        #expect(model.rekeyGesture(from, to: to))
        model.setShortcutBase(.hyper)
        let old = try #require(ShortcutBase.moved(from, to: .hyper))
        let new = try #require(ShortcutBase.moved(to, to: .hyper))
        for name in ["Work", "Home"] {
            #expect(gesture(model, new, name) == Self.one, "\(name)")
            #expect(gesture(model, old, name) == nil, "\(name)")
        }
        #expect(gesture(model, old, "Travel") == Self.one)
        #expect(gesture(model, new, "Travel") == nil)
    }
}

import Foundation
import Testing

@testable import KiwiDeskCore

/// A value not set to All profiles is the profile's own, also when an
/// edit makes it equal to the shared one (#4448). Read back from the
/// files, since the Float list is stored as a difference.
@Suite("An own value stays the profile's (#4448)", .serialized)
@MainActor
struct OwnValueStaysTests {
    private static let app = "com.example.app"
    private static let foo = "com.example.app:foo"
    private static let bar = "com.example.app:bar"
    private static let baz = "com.example.app:baz"

    /// "Foo" shared; Work stores "Bar" alone, so it floats both.
    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-ownstays-\(UUID().uuidString)")
        )
        var base = GuiConfig()
        base.floatRules = [Self.foo]
        try core.guiConfigStore.save(base)
        for name in ["Home", "Work"] {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: ["\(name):1x1"])],
                spaceModes: [:],
                settings: TilingSettings()
            )
            if name == "Work" {
                profile.floatRules = RuleListOverride(rules: [Self.bar: true])
            }
            try core.profiles.save(profile)
        }
        return core
    }

    private func save(
        _ core: KiwiCore,
        _ value: [String],
        on editing: String,
        reach: RuleReach
    ) throws {
        var snapshot = try #require(core.ruleReachSnapshot())
        snapshot.floatRules.apply(
            Self.app,
            value: value,
            reach: reach,
            editing: editing
        )
        try core.saveRuleReach(snapshot)
    }

    private func floats(_ core: KiwiCore, _ name: String) throws -> [String] {
        let snapshot = try #require(core.ruleReachSnapshot())
        return snapshot.floatRules.resolved(Self.app, for: name) ?? []
    }

    @Test("A Float list edited to equal the shared one leaves later edits")
    func floatListStaysOwn() throws {
        let core = try makeCore()
        #expect(try floats(core, "Work") == [Self.bar, Self.foo])

        try save(core, [Self.foo], on: "Work", reach: .listed(["Work"]))
        #expect(try floats(core, "Work") == [Self.foo])
        let stored = try #require(core.ruleReachSnapshot())
        #expect(!stored.floatRules.follows(Self.app, "Work"))

        try save(
            core,
            [Self.baz, Self.foo],
            on: "Home",
            reach: .shared(joining: [])
        )
        #expect(try floats(core, "Home") == [Self.baz, Self.foo])
        #expect(try floats(core, "Work") == [Self.foo])
    }

    @Test("Ticking All profiles makes the profile follow again")
    func allProfilesFollows() throws {
        let core = try makeCore()
        try save(core, [Self.foo], on: "Work", reach: .listed(["Work"]))
        try save(core, [Self.foo], on: "Work", reach: .shared(joining: []))
        try save(
            core,
            [Self.baz, Self.foo],
            on: "Home",
            reach: .shared(joining: [])
        )
        #expect(try floats(core, "Work") == [Self.baz, Self.foo])
    }
}

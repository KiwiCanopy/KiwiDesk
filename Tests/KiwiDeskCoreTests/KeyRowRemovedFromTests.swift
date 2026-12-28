import Foundation
import Testing

@testable import KiwiDeskCore

/// A row trashed for some of the profiles that have it (#4393).
@Suite("A row removed from the profiles named (#4393)")
struct KeyRowRemovedFromTests {
    private static let safari = "safari()"

    private func own(_ rows: [(chord: String, lua: String)])
        -> KeyLayerOverride
    {
        KeyLayerOverride(layers: KeyDesk.layers(rows))
    }

    /// Work's page with ⌥S trashed as `removal`, saved.
    private func trashed(
        _ start: KeyDesk,
        _ removal: RuleRemoval,
        isLoaded: Bool = true
    ) throws -> KeyDesk {
        var desk = start
        var page = desk.page("Work", isLoaded: isLoaded)
        let id = try #require(page.id(Self.safari, "alt+s"))
        page.drop(id)
        page.removals[id] = removal
        desk.save(page)
        return desk
    }

    private func shared(home: KeyLayerOverride? = nil) -> KeyDesk {
        KeyDesk(
            base: KeyDesk.layers([("alt+s", Self.safari)]),
            overrides: [("Work", nil), ("Home", home), ("Travel", nil)]
        )
    }

    @Test("a shared row stays for the rest", arguments: [true, false])
    func sharedRow(_ isLoaded: Bool) throws {
        let desk = try trashed(
            shared(),
            .from(["Work", "Home"]),
            isLoaded: isLoaded
        )
        #expect(desk.runs(nil) == ["alt+s safari()"])
        #expect(desk.runs("Work").isEmpty)
        #expect(desk.runs("Home").isEmpty)
        #expect(desk.runs("Travel") == ["alt+s safari()"])
        #expect(desk.file("Home") == ["-alt+s safari()"])
        // The page opens on what was saved.
        var snapshot = desk.snapshot
        snapshot.encodeKeys(desk.page("Work", isLoaded: isLoaded))
        #expect(!snapshot.keyBaseMoved)
        #expect(!snapshot.keyOverrideMoved("Home"))
    }

    @Test("a row several profiles own stays with the rest")
    func ownRow() throws {
        let row = [(chord: "alt+s", lua: Self.safari)]
        let desk = KeyDesk(
            base: KeyDesk.layers([]),
            overrides: ["Work", "Home", "Travel"].map { ($0, own(row)) }
        )
        let saved = try trashed(desk, .from(["Work", "Home"]))
        #expect(saved.runs("Work").isEmpty)
        #expect(saved.runs("Home").isEmpty)
        #expect(saved.runs("Travel") == ["alt+s safari()"])
    }

    /// Home has the shared row in words of its own.
    @Test(
        "a copy in a profile's own words goes too",
        arguments: [RuleRemoval.from(["Work", "Home"]), .everywhere]
    )
    func ownWords(_ removal: RuleRemoval) throws {
        var home = own([("alt+s", Self.safari)])
        home.layers[0].bindings[0].desc = "Browser"
        let start = shared(home: home)
        try #require(start.file("Home") == ["alt+s safari()"])
        let desk = try trashed(start, removal)
        #expect(desk.runs("Home").isEmpty)
        #expect(desk.runs("Travel").isEmpty == (removal == .everywhere))
    }

    /// Home has the action on another key, and was ticked in the draft.
    @Test("a named profile that never had the row keeps its file")
    func namedWithoutIt() throws {
        var home = own([("alt+h", Self.safari)])
        home.removed = [KeyLayer.defaultName: ["alt+s"]]
        let start = shared(home: home)
        let desk = try trashed(start, .from(["Work", "Home"]))
        #expect(desk.file("Home") == start.file("Home"))
    }

    /// Work's own row covers the chord, so only the mark says it.
    @Test("a row left out stays so under an own one on its key")
    func ownRowOnItsKey() throws {
        var desk = shared()
        var page = desk.page("Work")
        let id = try #require(page.id(Self.safari, "alt+s"))
        page.drop(id)
        page.removals[id] = .from(["Work", "Home"])
        let new = KeyBinding(combo: "alt+s", lua: "new()")
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = .listed(["Work"])
        desk.save(page)
        #expect(desk.file("Work") == ["alt+s new()", "-alt+s safari()"])
        #expect(desk.runs("Travel") == ["alt+s safari()"])
    }

    /// The freed chord goes to a new shared row.
    @Test("who kept the row is told when its key is taken")
    func keptThenTaken() throws {
        let desk = shared()
        var page = desk.page("Work")
        let id = try #require(page.id(Self.safari, "alt+s"))
        page.drop(id)
        page.removals[id] = .from(["Work", "Home"])
        let new = KeyBinding(combo: "alt+s", lua: "new()")
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = .shared(joining: [])
        var snapshot = desk.snapshot
        snapshot.encodeKeys(page)
        let row = try #require(snapshot.keyReach.rows[new.id])
        let lost = row.evicted.mapValues(\.binding.lua)
        #expect(lost == ["Travel": Self.safari])
    }
}

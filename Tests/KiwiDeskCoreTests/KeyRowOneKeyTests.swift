import Foundation
import Testing

@testable import KiwiDeskCore

/// A new shared key of an action takes the place of the one the page
/// gave up, in every profile (#4395, #4457), and a chord counts however
/// it is spelled (#4396).
@Suite("One key for one action in every profile (#4395, #4457)")
struct KeyRowOneKeyTests {
    private static let safari = "safari()"
    private static let mine = "mine()"

    private func own(_ rows: [(chord: String, lua: String)])
        -> KeyLayerOverride
    {
        KeyLayerOverride(layers: KeyDesk.layers(rows))
    }

    /// ⌥S runs Safari everywhere; Work has a row of its own on ⌥M.
    private func desk(
        shared: String = "alt+s",
        home: KeyLayerOverride? = nil
    ) -> KeyDesk {
        KeyDesk(
            base: KeyDesk.layers([(shared, Self.safari)]),
            overrides: [
                ("Work", own([("alt+m", Self.mine)])),
                ("Home", home), ("Travel", nil),
            ]
        )
    }

    private var everyone: RuleReach {
        .everyProfile(["Work", "Home", "Travel"])
    }

    /// A Built-in row leaves the page with its key (#4395).
    @Test("a key recorded after Replace and ticked for all is the only one")
    func afterReplace() throws {
        var desk = desk()
        var page = desk.page("Work")
        let holder = try #require(page.id(Self.safari, "alt+s"))
        page.released = [holder]
        page.drop(holder)
        page.edit(try #require(page.id(Self.mine, "alt+m"))) {
            $0.combo = "alt+s"
        }
        let new = KeyBinding(combo: "alt+f", lua: Self.safari)
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = everyone
        desk.save(page)
        #expect(desk.runs(nil) == ["alt+f safari()"])
        #expect(desk.runs("Home") == ["alt+f safari()"])
        #expect(desk.runs("Work") == ["alt+s mine()", "alt+f safari()"])
    }

    @Test("a key added after a removal here, ticked for all, is the only one")
    func afterRemovalHere() throws {
        var desk = desk()
        var page = desk.page("Work")
        page.drop(try #require(page.id(Self.safari, "alt+s")), .here)
        let new = KeyBinding(combo: "alt+f", lua: Self.safari)
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = everyone
        desk.save(page)
        #expect(desk.chords(Self.safari, "Home") == ["alt+f"])
        #expect(desk.chords(Self.safari, nil) == ["alt+f"])
    }

    /// Work left the shared key out in an earlier Save.
    @Test("an own key ticked for all replaces the shared one")
    func ownRowShared() throws {
        var desk = KeyDesk(
            base: KeyDesk.layers([("alt+s", Self.safari)]),
            overrides: [
                (
                    "Work",
                    KeyLayerOverride(
                        layers: KeyDesk.layers([("alt+f", Self.safari)]),
                        removed: [KeyLayer.defaultName: ["alt+s"]]
                    )
                ),
                ("Home", nil),
            ]
        )
        var page = desk.page("Work")
        let id = try #require(page.id(Self.safari, "alt+f"))
        page.picks[id] = .everyProfile(["Work", "Home"])
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+f safari()"])
        #expect(desk.runs(nil) == ["alt+f safari()"])
    }

    /// Home had ⌥F for it already, beside the shared ⌥S.
    @Test("a profile with the new key of its own loses the old one")
    func ownCopyInHome() throws {
        var desk = desk(home: own([("alt+f", Self.safari)]))
        var page = desk.page("Work")
        page.drop(try #require(page.id(Self.safari, "alt+s")), .here)
        let new = KeyBinding(combo: "alt+f", lua: Self.safari)
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = .shared(joining: [])
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+f safari()"])
        #expect(desk.runs(nil) == ["alt+f safari()"])
    }

    /// Home's own row sits on the new chord, so Home never gets it.
    @Test("a profile the new key does not reach keeps the old one")
    func coveredInHome() throws {
        var desk = desk(home: own([("alt+f", "calendar()")]))
        var page = desk.page("Work")
        page.drop(try #require(page.id(Self.safari, "alt+s")), .here)
        let new = KeyBinding(combo: "alt+f", lua: Self.safari)
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = .shared(joining: [])
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+f calendar()", "alt+s safari()"])
        #expect(desk.chords(Self.safari, "Travel") == ["alt+f"])
    }

    /// Work and Home own the action together, and lose its key together.
    @Test("the next key goes to each profile that lost the old one")
    func ownedByTwo() throws {
        let both = own([("alt+m", Self.mine), ("alt+s", Self.safari)])
        var desk = KeyDesk(
            base: KeyDesk.layers([]),
            overrides: [("Work", both), ("Home", both), ("Travel", nil)]
        )
        var page = desk.page("Work")
        let holder = try #require(page.id(Self.safari, "alt+s"))
        page.released = [holder]
        page.drop(holder)
        page.edit(try #require(page.id(Self.mine, "alt+m"))) {
            $0.combo = "alt+s"
        }
        page.add(
            KeyBinding(combo: "alt+f", lua: Self.safari),
            to: KeyLayer.defaultName
        )
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+s mine()", "alt+f safari()"])
        #expect(desk.runs("Travel").isEmpty)
    }

    @Test("the next key stays here where the other kept the old one")
    func ownedByTwoKept() throws {
        let both = own([("alt+m", Self.mine), ("alt+s", Self.safari)])
        var desk = KeyDesk(
            base: KeyDesk.layers([]),
            overrides: [("Work", both), ("Home", both)]
        )
        var page = desk.page("Work")
        let holder = try #require(page.id(Self.safari, "alt+s"))
        page.released = [holder]
        page.drop(holder)
        page.add(
            KeyBinding(combo: "alt+f", lua: Self.safari),
            to: KeyLayer.defaultName
        )
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+m mine()", "alt+s safari()"])
    }

    /// Work left ⌥L out long ago and still shows ⌥J.
    @Test("a further key beside one the page shows replaces nothing")
    func furtherKey() throws {
        var desk = KeyDesk(
            base: KeyDesk.layers([("alt+j", "a()"), ("alt+l", "a()")]),
            overrides: [
                (
                    "Work",
                    KeyLayerOverride(
                        layers: [],
                        removed: [KeyLayer.defaultName: ["alt+l"]]
                    )
                ),
                ("Home", nil),
            ]
        )
        var page = desk.page("Work")
        let new = KeyBinding(combo: "alt+n", lua: "a()")
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = .everyProfile(["Work", "Home"])
        desk.save(page)
        #expect(desk.chords("a()", "Work") == ["alt+j", "alt+n"])
        #expect(desk.chords("a()", "Home") == ["alt+j", "alt+l", "alt+n"])
    }

    // MARK: Spellings (#4396)

    /// A file covers a shared row by its text, which only one of the two
    /// can match. Covered is not left out: both get the next chord.
    @Test("own rows in two spellings both keep the chord")
    func coveredInTwoSpellings() throws {
        var desk = KeyDesk(
            base: KeyDesk.layers([("alt+s", Self.safari)]),
            overrides: [
                ("Work", nil), ("Home", own([("alt+f", "notes()")])),
                ("Travel", own([("option+f", "notes()")])),
            ]
        )
        var page = desk.page("Work")
        page.edit(try #require(page.id(Self.safari, "alt+s"))) {
            $0.combo = "option+f"
        }
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+f notes()"])
        #expect(desk.runs("Travel") == ["alt+f notes()"])
        page = desk.page("Work")
        page.edit(try #require(page.id(Self.safari, "alt+f"))) {
            $0.combo = "alt+g"
        }
        desk.save(page)
        for name in ["Home", "Travel"] {
            #expect(
                desk.runs(name) == ["alt+f notes()", "alt+g safari()"],
                "\(name)"
            )
        }
    }

    @Test("a ticked row takes a chord spelled another way")
    func otherSpelling() throws {
        var desk = desk(shared: "cmd+alt+t")
        var page = desk.page("Work")
        page.drop(try #require(page.id(Self.safari, "cmd+alt+t")), .here)
        let id = try #require(page.id(Self.mine, "alt+m"))
        page.edit(id) { $0.combo = "option+command+t" }
        page.picks[id] = .listed(["Work", "Home"])
        desk.save(page)
        #expect(desk.runs("Home") == ["cmd+alt+t mine()"])
        #expect(desk.runs("Travel") == ["cmd+alt+t safari()"])
    }

    @Test("a ticked row takes a profile's own chord spelled another way")
    func otherOwnSpelling() throws {
        var desk = KeyDesk(
            base: KeyDesk.layers([("option+t", Self.safari)]),
            overrides: [
                ("Work", own([("alt+m", Self.mine)])),
                (
                    "Home",
                    KeyLayerOverride(
                        layers: KeyDesk.layers([("opt+t", "notes()")]),
                        removed: [KeyLayer.defaultName: ["option+t"]]
                    )
                ),
            ]
        )
        var page = desk.page("Work")
        page.drop(try #require(page.id(Self.safari, "option+t")), .here)
        let id = try #require(page.id(Self.mine, "alt+m"))
        page.edit(id) { $0.combo = "alt+t" }
        page.picks[id] = .listed(["Work", "Home"])
        desk.save(page)
        #expect(desk.runs("Home") == ["option+t mine()"])
    }

    @Test("a row nobody edits keeps its spelling")
    func uneditedSpelling() {
        let desk = desk(home: own([("option+s", "notes()")]))
        var snapshot = desk.snapshot
        snapshot.encodeKeys(desk.page("Home"))
        #expect(!snapshot.pageMoved)
        #expect(!snapshot.keyBaseMoved)
    }

    @Test("the checklist names a rival spelled another way")
    func rivalSpelling() {
        let desk = desk(shared: "cmd+alt+t")
        let row = KeyRow(
            layer: KeyLayer.defaultName,
            binding: KeyBinding(combo: "option+command+t", lua: Self.mine)
        )
        let index = KeyRowIndex(desk.snapshot.keyLayers)
        #expect(
            index.rival(of: row, for: "Home")?.binding.lua == Self.safari
        )
    }
}

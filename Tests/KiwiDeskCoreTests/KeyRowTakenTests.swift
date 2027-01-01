import Foundation
import Testing

@testable import KiwiDeskCore

/// A row whose key the page alone gave up, to Replace or to a × kept
/// here. The others lose it only to a row they all get (#4382).
@Suite("A key only this page gives up (#4382)")
struct KeyRowTakenTests {
    private static let safari = "safari()"
    private static let mine = "mine()"

    private func own(_ rows: [(chord: String, lua: String)])
        -> KeyLayerOverride
    {
        KeyLayerOverride(layers: KeyDesk.layers(rows))
    }

    /// ⌥S runs Safari everywhere; Work has a row of its own on ⌥M.
    private var desk: KeyDesk {
        KeyDesk(
            base: KeyDesk.layers([("alt+s", Self.safari)]),
            overrides: [
                ("Work", own([("alt+m", Self.mine)])),
                ("Home", nil),
                ("Travel", nil),
            ]
        )
    }

    /// Replace on the row of `mine`, on Work's page.
    private func replaced(
        _ start: KeyDesk,
        isLoaded: Bool = true,
        chord: String = "alt+s",
        pick: RuleReach? = nil,
        holder new: String = "",
        emptied: RuleReach? = nil
    ) throws -> KeyDesk {
        var desk = start
        var page = desk.page("Work", isLoaded: isLoaded)
        let holder = try #require(page.id(Self.safari, "alt+s"))
        let taker = try #require(page.id(Self.mine, "alt+m"))
        page.released = [holder]
        page.edit(holder) { $0.combo = new }
        page.edit(taker) { $0.combo = chord }
        page.picks[taker] = pick
        page.picks[holder] = emptied
        desk.save(page)
        return desk
    }

    @Test("an own row takes it here alone", arguments: [true, false])
    func ownRowTakes(_ isLoaded: Bool) throws {
        let desk = try replaced(self.desk, isLoaded: isLoaded)
        #expect(desk.runs(nil) == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["alt+s mine()", " safari()"])
        #expect(desk.runs("Home") == ["alt+s safari()"])
        // The page opens on what was saved.
        var snapshot = desk.snapshot
        snapshot.encodeKeys(desk.page("Work", isLoaded: isLoaded))
        #expect(!snapshot.keyBaseMoved)
        #expect(!snapshot.keyOverrideMoved("Home"))
    }

    @Test("the chord is read, not its spelling")
    func otherSpelling() throws {
        let desk = try replaced(self.desk, chord: "option+s")
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["option+s mine()", " safari()"])
    }

    @Test("a new row on a stored page takes it there alone")
    func newRowOnAStoredPage() throws {
        var desk = desk
        var page = desk.page("Work", isLoaded: false)
        let holder = try #require(page.id(Self.safari, "alt+s"))
        page.released = [holder]
        page.edit(holder) { $0.combo = "" }
        page.add(
            KeyBinding(combo: "alt+s", lua: "new()"),
            to: KeyLayer.defaultName
        )
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.chords("new()", "Work") == ["alt+s"])
    }

    @Test("a row ticked for some profiles takes it in those")
    func listedRowTakes() throws {
        let desk = try replaced(self.desk, pick: .listed(["Work", "Home"]))
        #expect(desk.chords(Self.mine, "Home") == ["alt+s"])
        #expect(desk.chords(Self.safari, "Home").isEmpty)
        #expect(desk.runs("Travel") == ["alt+s safari()"])
        #expect(desk.runs(nil) == ["alt+s safari()"])
    }

    @Test("a shared row takes it everywhere")
    func sharedRowTakes() throws {
        let desk = try replaced(self.desk, pick: .shared(joining: []))
        #expect(desk.chords(Self.mine, "Home") == ["alt+s"])
        #expect(desk.chords(Self.safari, "Home") == [""])
    }

    /// The row that took the chord has moved on (#4382 ▸ review).
    @Test("a third chord on the taking row gives nothing away")
    func takerMovesOn() throws {
        let desk = try replaced(self.desk, chord: "alt+d")
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["alt+d mine()", " safari()"])
    }

    @Test("the row's next key is this page's too")
    func holderRebound() throws {
        let desk = try replaced(self.desk, holder: "alt+f")
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["alt+s mine()", "alt+f safari()"])
    }

    @Test("a row back on its own key is shared again")
    func holderBack() throws {
        let desk = try replaced(
            self.desk,
            chord: "alt+d",
            holder: "alt+s"
        )
        #expect(desk.file("Work") == ["alt+d mine()"])
        #expect(desk.runs(nil) == ["alt+s safari()"])
    }

    /// Replace takes a Built-in row off the page, its next key being a
    /// new row.
    @Test(
        "a row Replace removed stays in the others",
        arguments: ["alt+s", "option+s", "alt+d"]
    )
    func removedRow(_ chord: String) throws {
        var desk = desk
        var page = desk.page("Work")
        let holder = try #require(page.id(Self.safari, "alt+s"))
        page.released = [holder]
        page.drop(holder)
        page.edit(try #require(page.id(Self.mine, "alt+m"))) {
            $0.combo = chord
        }
        page.add(
            KeyBinding(combo: "alt+f", lua: Self.safari),
            to: KeyLayer.defaultName
        )
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.chords(Self.safari, "Work") == ["alt+f"])
    }

    @Test("a removed row goes everywhere to a shared one")
    func removedToShared() throws {
        var desk = desk
        var page = desk.page("Work")
        let holder = try #require(page.id(Self.safari, "alt+s"))
        page.released = [holder]
        page.drop(holder)
        page.add(
            KeyBinding(combo: "alt+s", lua: "new()"),
            to: KeyLayer.defaultName
        )
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+s new()"])
    }

    @Test("a pick on the emptied row wins")
    func pickWins() throws {
        let desk = try replaced(self.desk, emptied: .shared(joining: []))
        #expect(desk.chords(Self.safari, "Home") == [""])
    }

    @Test("a row several profiles own stays in the others")
    func rowOfSeveralProfiles() throws {
        let start = KeyDesk(
            base: KeyDesk.layers([]),
            overrides: [
                ("Work", own([("alt+m", Self.mine), ("alt+s", Self.safari)])),
                ("Home", own([("alt+s", Self.safari)])),
                ("Travel", nil),
            ]
        )
        let desk = try replaced(start)
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["alt+s mine()", " safari()"])
    }

    @Test("a chord cleared, not taken, goes as its row does")
    func clearedAlone() throws {
        var desk = desk
        var page = desk.page("Work")
        page.edit(try #require(page.id(Self.safari, "alt+s"))) {
            $0.combo = ""
        }
        desk.save(page)
        #expect(desk.runs("Home") == [" safari()"])
    }

    /// A sequence is no taker of its own key (#4401).
    @Test("a sequence back on its key, edited, is this page's")
    func editedSequenceBack() throws {
        let tree = KeyBinding(
            combo: "alt+k",
            kind: .sequence,
            steps: [KeyBinding(combo: "a", lua: "one()")]
        )
        var desk = KeyDesk(
            base: [KeyLayer(name: KeyLayer.defaultName, bindings: [tree])],
            overrides: [("Work", nil), ("Home", nil)]
        )
        var page = desk.page("Work")
        let id = page.layers[0].bindings[0].id
        page.released = [id]
        page.edit(id) { $0.steps?[0].lua = "two()" }
        desk.save(page)
        func step(_ name: String) -> String? {
            desk.layers(name).first?.bindings.first?.steps?.first?.lua
        }
        #expect(step("Work") == "two()")
        #expect(step("Home") == "one()")
    }
}
